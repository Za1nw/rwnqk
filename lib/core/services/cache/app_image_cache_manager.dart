import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cronet_http/cronet_http.dart';
import 'package:cupertino_http/cupertino_http.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:http/http.dart' as http;
import 'package:http2/transport.dart' as h2;
import 'package:rwnaqk_frontend/core/services/cache/app_image_storage_service.dart';
import 'package:rwnaqk_frontend/core/services/cache/image_cache_config.dart';
import 'package:rwnaqk_frontend/core/services/firebase/firebase_remote_config_service.dart';

/// مهلات صارمة متوازنة:
/// - سقف كلي واحد لكل صورة حتى لا تتكدّس مهلات الطبقات (HTTP/3 + HTTP/2 + HTTP/1.1) وتُعلّق البطاقة.
const Duration _kOverallImageTimeout = Duration(seconds: 20);
const Duration _kImageConnectTimeout = Duration(seconds: 8);
const Duration _kImageRequestTimeout = Duration(seconds: 10);
const Duration _kImageChunkTimeout = Duration(seconds: 10);
const Duration _kImageIdleCloseDelay = Duration(seconds: 30);
const int _kMaxImageAttempts = 2;

String _sanitizeUrlForLog(String url) {
  final uri = Uri.tryParse(url);
  if (uri == null || uri.host.isEmpty) return '<invalid-url>';
  final cleanPath = uri.path.isEmpty ? '/' : uri.path;
  return '${uri.scheme}://${uri.host}$cleanPath';
}

void _logImageFailure({
  required String url,
  required String stage,
  required Object error,
  required int elapsedMs,
  int? statusCode,
}) {
  if (!kDebugMode) return;
  final statusPart = statusCode != null ? ' status=$statusCode' : '';
  debugPrint(
    '[ImageLoadError] stage=$stage elapsed=${elapsedMs}ms$statusPart '
    'error=${error.runtimeType} url=${_sanitizeUrlForLog(url)} details=$error',
  );
}

class _TimeoutFileServiceResponse implements FileServiceResponse {
  _TimeoutFileServiceResponse(this._delegate);

  final FileServiceResponse _delegate;

  @override
  Stream<List<int>> get content => _delegate.content.timeout(
    _kImageChunkTimeout,
    onTimeout: (sink) {
      sink.addError(
        TimeoutException('Image stream stalled', _kImageChunkTimeout),
      );
      sink.close();
    },
  );

  @override
  int? get contentLength => _delegate.contentLength;

  @override
  int get statusCode => _delegate.statusCode;

  @override
  DateTime get validTill => _delegate.validTill;

  @override
  String? get eTag => _delegate.eTag;

  @override
  String get fileExtension => _delegate.fileExtension;
}

class _Http2FileServiceResponse implements FileServiceResponse {
  _Http2FileServiceResponse({
    required this.content,
    required this.statusCode,
    required this.contentLength,
    required this.validTill,
    required this.eTag,
    required this.fileExtension,
  });

  @override
  final Stream<List<int>> content;

  @override
  final int statusCode;

  @override
  final int? contentLength;

  @override
  final DateTime validTill;

  @override
  final String? eTag;

  @override
  final String fileExtension;
}

/// اتصال HTTP/2 مشترك لكل نطاق HTTPS لتقليل مصافحات TCP/TLS المتكررة.
class _PooledHttp2Origin {
  _PooledHttp2Origin({
    required this.host,
    required this.port,
  });

  final String host;
  final int port;

  Future<h2.ClientTransportConnection?>? _opening;
  h2.ClientTransportConnection? _connection;
  Timer? _idleTimer;
  bool _http2Unsupported = false;

  Future<h2.ClientTransportConnection?> acquire() async {
    if (_http2Unsupported) return null;

    if (_connection != null && _connection!.isOpen) {
      _idleTimer?.cancel();
      return _connection;
    }

    if (_connection != null && !_connection!.isOpen) {
      _dropConnection();
    }

    return _opening ??= _open();
  }

  Future<h2.ClientTransportConnection?> _open() async {
    try {
      final socket = await SecureSocket.connect(
        host,
        port,
        supportedProtocols: const ['h2', 'http/1.1'],
      ).timeout(_kImageConnectTimeout);

      if (socket.selectedProtocol != 'h2') {
        socket.destroy();
        _http2Unsupported = true;
        _opening = null;
        return null;
      }

      final connection = h2.ClientTransportConnection.viaSocket(socket);
      _connection = connection;
      connection.onActiveStateChanged = (active) {
        _idleTimer?.cancel();
        if (!active && identical(_connection, connection)) {
          _idleTimer = Timer(_kImageIdleCloseDelay, () {
            if (identical(_connection, connection)) {
              _dropConnection();
            }
          });
        }
      };
      return connection;
    } catch (_) {
      _opening = null;
      rethrow;
    }
  }

  void _dropConnection() {
    _idleTimer?.cancel();
    _idleTimer = null;
    final connection = _connection;
    _connection = null;
    _opening = null;
    if (connection != null) {
      unawaited(
        connection.terminate().catchError((Object _) {}),
      );
    }
  }

  void resetOnError(h2.ClientTransportConnection? failed) {
    if (failed == null || identical(_connection, failed)) {
      _dropConnection();
    }
  }
}

class _ResilientImageFileService extends FileService {
  _ResilientImageFileService()
    : _http1Fallback = HttpFileService(),
      _nativeHttp3Service = _createNativeHttp3Service() {
    concurrentFetches = 6;
  }

  final HttpFileService _http1Fallback;
  final HttpFileService? _nativeHttp3Service;
  final Map<String, _PooledHttp2Origin> _origins = {};

  /// إنشاء عميل HTTP/3 (QUIC) أصلي للنظام: Cronet على أندرويد وNSURLSession على iOS/macOS.
  /// نُعطّل كاش القرص الداخلي لكل عميل حتى تبقى ميزانية الكاش محكومة حصراً بـ AppImageStorageService (100 MB).
  static HttpFileService? _createNativeHttp3Service() {
    if (kIsWeb) return null;

    try {
      http.Client? client;
      if (Platform.isAndroid) {
        final engine = CronetEngine.build(
          cacheMode: CacheMode.disabled,
          enableQuic: true,
          enableHttp2: true,
          enableBrotli: true,
          userAgent: 'RwnaqkApp/1.0',
        );
        client = CronetClient.fromCronetEngine(engine, closeEngine: true);
      } else if (Platform.isIOS || Platform.isMacOS) {
        final config = URLSessionConfiguration.ephemeralSessionConfiguration()
          ..allowsCellularAccess = true
          ..timeoutIntervalForRequest = _kImageRequestTimeout;
        client = CupertinoClient.fromSessionConfiguration(config);
      }

      if (client == null) return null;
      return HttpFileService(httpClient: client);
    } catch (error) {
      if (kDebugMode) {
        debugPrint(
          '[AppImageCacheManager] Native HTTP/3 client unavailable (${error.runtimeType}); using HTTP/2/HTTP/1.1 fallback.',
        );
      }
      return null;
    }
  }

  @override
  Future<FileServiceResponse> get(
    String url, {
    Map<String, String>? headers,
  }) async {
    final uri = Uri.tryParse(url);
    final clock = Stopwatch()..start();
    Object? lastError;
    StackTrace? lastStack;

    Duration remainingBudget() {
      final left = _kOverallImageTimeout - clock.elapsed;
      return left.isNegative ? Duration.zero : left;
    }

    Duration stageTimeout([Duration cap = _kImageRequestTimeout]) {
      final left = remainingBudget();
      if (left <= Duration.zero) {
        throw TimeoutException(
          'Overall image timeout exceeded',
          _kOverallImageTimeout,
        );
      }
      return left < cap ? left : cap;
    }

    for (var attempt = 1; attempt <= _kMaxImageAttempts; attempt++) {
      // المحاولة الأولى: عميل النظام الأصلي HTTP/3 (QUIC) عند تفعيله عبر Remote Config مع تراجع داخلي تلقائي إلى HTTP/2 وHTTP/1.1.
      final http3Enabled =
          FirebaseRemoteConfigService.instance.current.networkHttp3Enabled;
      final useNativeHttp3 =
          attempt == 1 &&
          http3Enabled &&
          _nativeHttp3Service != null &&
          uri != null &&
          uri.isScheme('https');

      if (useNativeHttp3) {
        try {
          final response = await _nativeHttp3Service
              .get(url, headers: headers)
              .timeout(stageTimeout());
          return _TimeoutFileServiceResponse(response);
        } catch (error, stack) {
          lastError = error;
          lastStack = stack;
          _logImageFailure(
            url: url,
            stage: 'http3-native#$attempt',
            error: error,
            elapsedMs: clock.elapsedMilliseconds,
          );
        }
      } else if (attempt == 1 &&
          uri != null &&
          uri.isScheme('https') &&
          uri.host.isNotEmpty) {
        // إذا لم يتوفر عميل HTTP/3 الأصلي نجرّب اتصال HTTP/2 المشترك.
        try {
          final h2Response = await _getOverHttp2(
            uri,
            headers: headers,
            requestTimeout: stageTimeout(),
          );
          if (h2Response != null) {
            return _TimeoutFileServiceResponse(h2Response);
          }
        } catch (error, stack) {
          lastError = error;
          lastStack = stack;
          _logImageFailure(
            url: url,
            stage: 'http2#$attempt',
            error: error,
            elapsedMs: clock.elapsedMilliseconds,
          );
        }
      }

      if (remainingBudget() <= Duration.zero) {
        break;
      }

      try {
        final response = await _http1Fallback
            .get(url, headers: headers)
            .timeout(stageTimeout());
        return _TimeoutFileServiceResponse(response);
      } catch (error, stack) {
        lastError = error;
        lastStack = stack;
        _logImageFailure(
          url: url,
          stage: 'http1#$attempt',
          error: error,
          elapsedMs: clock.elapsedMilliseconds,
        );
        final isRetryable = _isRetryableError(error);
        if (!isRetryable ||
            attempt >= _kMaxImageAttempts ||
            remainingBudget() <= Duration.zero) {
          Error.throwWithStackTrace(error, stack);
        }
      }
    }

    final finalError =
        lastError ??
        TimeoutException(
          'Overall image timeout exceeded',
          _kOverallImageTimeout,
        );
    _logImageFailure(
      url: url,
      stage: 'final-fail',
      error: finalError,
      elapsedMs: clock.elapsedMilliseconds,
    );
    Error.throwWithStackTrace(finalError, lastStack ?? StackTrace.current);
  }

  bool _isRetryableError(Object error) {
    return error is TimeoutException ||
        error is SocketException ||
        error is HandshakeException ||
        error is HttpException ||
        error is h2.TransportException;
  }

  Future<FileServiceResponse?> _getOverHttp2(
    Uri uri, {
    Map<String, String>? headers,
    Duration requestTimeout = _kImageRequestTimeout,
  }) async {
    final port = uri.hasPort ? uri.port : 443;
    final key = '${uri.host.toLowerCase()}:$port';
    final origin = _origins.putIfAbsent(
      key,
      () => _PooledHttp2Origin(host: uri.host, port: port),
    );

    h2.ClientTransportConnection? connection;
    try {
      connection = await origin.acquire();
      if (connection == null || !connection.isOpen) {
        return null;
      }

      final requestHeaders = <h2.Header>[
        h2.Header.ascii(':method', 'GET'),
        h2.Header.ascii(':scheme', 'https'),
        h2.Header.ascii(':authority', uri.authority),
        h2.Header.ascii(
          ':path',
          uri.hasQuery ? '${uri.path}?${uri.query}' : uri.path,
        ),
        h2.Header.ascii('accept', 'image/*,*/*;q=0.8'),
      ];

      if (headers != null) {
        for (final entry in headers.entries) {
          final lowerKey = entry.key.toLowerCase();
          if (const {
            'connection',
            'host',
            'content-length',
            'accept-encoding',
            'transfer-encoding',
            'upgrade',
            'keep-alive',
          }.contains(lowerKey)) {
            continue;
          }
          requestHeaders.add(
            h2.Header(ascii.encode(lowerKey), utf8.encode(entry.value)),
          );
        }
      }

      final stream = connection.makeRequest(requestHeaders, endStream: true);
      final messages = StreamIterator<h2.StreamMessage>(
        stream.incomingMessages.timeout(requestTimeout),
      );

      try {
        while (await messages.moveNext()) {
          final message = messages.current;
          if (message is! h2.HeadersStreamMessage) {
            throw const HttpException('Expected HTTP/2 response headers');
          }

          final responseHeaders = <String, String>{};
          for (final h in message.headers) {
            final name = ascii.decode(h.name).toLowerCase();
            final value = latin1.decode(h.value);
            responseHeaders[name] = value;
          }

          final statusRaw = responseHeaders[':status'];
          final statusCode = int.tryParse(statusRaw ?? '');
          if (statusCode == null) {
            throw const HttpException('Missing HTTP/2 :status header');
          }
          if (statusCode < 200) continue;

          // تحويلات 3xx تُعالج عبر عميل HTTP/1.1 لتجنب تكرار منطق التتبع.
          if (statusCode >= 300 && statusCode < 400) {
            stream.terminate();
            await messages.cancel();
            return null;
          }

          Stream<List<int>> bodyStream = _readBodyStream(messages, stream);
          if (statusCode != 204 &&
              statusCode != 304 &&
              responseHeaders['content-encoding']?.toLowerCase() == 'gzip') {
            bodyStream = gzip.decoder.bind(bodyStream);
          }

          final contentLength = responseHeaders['content-encoding'] == null
              ? int.tryParse(responseHeaders['content-length'] ?? '')
              : null;

          return _Http2FileServiceResponse(
            content: bodyStream,
            statusCode: statusCode,
            contentLength: contentLength,
            validTill: _parseValidTill(responseHeaders['cache-control']),
            eTag: responseHeaders['etag'],
            fileExtension: _resolveFileExtension(
              responseHeaders['content-type'],
              uri.path,
            ),
          );
        }

        throw const HttpException('HTTP/2 stream closed before headers');
      } catch (_) {
        stream.terminate();
        await messages.cancel();
        rethrow;
      }
    } catch (_) {
      origin.resetOnError(connection);
      rethrow;
    }
  }

  Stream<List<int>> _readBodyStream(
    StreamIterator<h2.StreamMessage> messages,
    h2.ClientTransportStream stream,
  ) async* {
    try {
      while (await messages.moveNext()) {
        final message = messages.current;
        if (message is h2.DataStreamMessage) {
          yield message.bytes;
        }
      }
    } finally {
      stream.terminate();
      await messages.cancel();
    }
  }

  DateTime _parseValidTill(String? cacheControl) {
    final fallback = DateTime.now().add(ImageCacheConfig.stalePeriod);
    if (cacheControl == null || cacheControl.isEmpty) return fallback;

    final match = RegExp(
      r'max-age\s*=\s*(\d+)',
      caseSensitive: false,
    ).firstMatch(cacheControl);
    if (match == null) return fallback;

    final seconds = int.tryParse(match.group(1) ?? '');
    if (seconds == null || seconds <= 0) return DateTime.now();

    return DateTime.now().add(Duration(seconds: seconds));
  }

  String _resolveFileExtension(String? contentType, String path) {
    final normalizedType = contentType?.split(';').first.trim().toLowerCase();
    switch (normalizedType) {
      case 'image/webp':
        return '.webp';
      case 'image/jpeg':
      case 'image/jpg':
        return '.jpg';
      case 'image/png':
        return '.png';
      case 'image/gif':
        return '.gif';
      case 'image/avif':
        return '.avif';
      case 'image/svg+xml':
        return '.svg';
    }

    final dotIndex = path.lastIndexOf('.');
    if (dotIndex != -1 && dotIndex > path.lastIndexOf('/')) {
      final ext = path.substring(dotIndex).toLowerCase();
      if (ext.length <= 6) return ext;
    }
    return '.file';
  }
}

/// مدير كاش الصور الموحد للتطبيق مع تحكم مركزي وحماية التخزين [AppImageCacheManager]
class AppImageCacheManager extends CacheManager with ImageCacheManager {
  static final AppImageCacheManager instance = AppImageCacheManager._();

  AppImageCacheManager._()
    : super(
        Config(
          ImageCacheConfig.cacheKey,
          stalePeriod: ImageCacheConfig.stalePeriod,
          maxNrOfCacheObjects: ImageCacheConfig.maxNrOfCacheObjects,
          fileService: _ResilientImageFileService(),
        ),
      );

  /// مسح الكاش بالكامل بالتزامن مع خدمة التخزين المحدودة
  @override
  Future<void> emptyCache() async {
    await super.emptyCache();
    await AppImageStorageService.instance.clearAllCache();
  }
}

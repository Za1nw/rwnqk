import 'dart:async';
import 'dart:io';

import 'package:cronet_http/cronet_http.dart';
import 'package:cupertino_http/cupertino_http.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// عميل HTTP/3 (QUIC) أصلي للنظام مخصص لقراءات API الآمنة (GET / HEAD) عبر Dio.
///
/// - يستخدم Cronet على Android وNSURLSession على iOS/macOS (مع تراجع داخلي تلقائي إلى HTTP/2 وHTTP/1.1).
/// - يُعطّل كاش القرص الداخلي لحماية خصوصية استجابات API والتوكنات.
/// - يُرجع `null` للطلبات غير المؤهلة (POST/PUT/PATCH/DELETE، FormData، Stream، HTTP) أو عند التعذر،
///   فيتراجع `ApiClient` تلقائياً إلى `StartupHttp2` أو `IOHttpClientAdapter`.
class ApiHttp3Client {
  ApiHttp3Client({http.Client? client}) : _injectedClient = client;

  final http.Client? _injectedClient;
  http.Client? _client;
  bool _initFailed = false;
  bool _closed = false;

  static const Set<String> _hopByHopHeaders = {
    'connection',
    'host',
    'content-length',
    'transfer-encoding',
    'upgrade',
    'keep-alive',
    'accept-encoding',
  };

  http.Client? _ensureClient() {
    if (_closed || _initFailed) return null;
    if (_injectedClient != null) return _injectedClient;
    if (_client != null) return _client;
    if (kIsWeb) {
      _initFailed = true;
      return null;
    }

    try {
      if (Platform.isAndroid) {
        final engine = CronetEngine.build(
          cacheMode: CacheMode.disabled,
          enableQuic: true,
          enableHttp2: true,
          enableBrotli: true,
          userAgent: 'RwnaqkApp/1.0',
        );
        _client = CronetClient.fromCronetEngine(engine, closeEngine: true);
      } else if (Platform.isIOS || Platform.isMacOS) {
        final config = URLSessionConfiguration.ephemeralSessionConfiguration()
          ..allowsCellularAccess = true;
        _client = CupertinoClient.fromSessionConfiguration(config);
      } else {
        _initFailed = true;
        return null;
      }
      return _client;
    } catch (error) {
      _initFailed = true;
      if (kDebugMode) {
        debugPrint(
          '[ApiHttp3] Native HTTP/3 client unavailable (${error.runtimeType}); using HTTP/2/HTTP/1.1.',
        );
      }
      return null;
    }
  }

  /// ينفّذ طلب `GET` أو `HEAD` فقط عبر عميل HTTP/3 الأصلي.
  /// يُرجع `null` إذا كان الطلب غير مؤهل أو تعذّر الإرسال قبل وصول الترويسات.
  Future<ResponseBody?> fetch(
    RequestOptions options,
    Future<void>? cancelFuture,
  ) async {
    final uri = options.uri;
    final method = options.method.toUpperCase();
    if (_closed ||
        (method != 'GET' && method != 'HEAD') ||
        options.data != null ||
        options.data is FormData ||
        options.data is Stream ||
        !uri.isScheme('https') ||
        uri.userInfo.isNotEmpty) {
      return null;
    }

    final client = _ensureClient();
    if (client == null) return null;
    if (options.cancelToken?.isCancelled == true) {
      throw options.cancelToken!.cancelError!;
    }

    final request = http.Request(method, uri);
    request.followRedirects = options.followRedirects;
    request.maxRedirects = options.maxRedirects;

    for (final entry in options.headers.entries) {
      final key = entry.key.toLowerCase();
      if (_hopByHopHeaders.contains(key)) continue;
      final value = entry.value;
      if (value == null) continue;
      final text = value is Iterable ? value.join(', ') : value.toString();
      if (text.contains(RegExp(r'[\r\n\x00]'))) continue;
      request.headers[entry.key] = text;
    }

    final timeout = options.receiveTimeout;
    final sendFuture = client.send(request);
    final http.StreamedResponse streamed;
    try {
      streamed = (timeout != null && timeout > Duration.zero)
          ? await sendFuture.timeout(timeout)
          : await sendFuture;
    } catch (error) {
      if (options.cancelToken?.isCancelled == true) {
        throw options.cancelToken!.cancelError!;
      }
      if (kDebugMode) {
        debugPrint(
          '[ApiHttp3] Fallback for $method ${uri.host}${uri.path} (${error.runtimeType}).',
        );
      }
      return null;
    }

    if (options.cancelToken?.isCancelled == true) {
      unawaited(streamed.stream.drain<void>().catchError((Object _) {}));
      throw options.cancelToken!.cancelError!;
    }

    options.extra['_protocol'] = 'h3-native';

    final responseHeaders = <String, List<String>>{};
    streamed.headers.forEach((key, value) {
      responseHeaders[key.toLowerCase()] = [value];
    });

    final streamController = StreamController<Uint8List>();
    late final StreamSubscription<List<int>> subscription;
    var finished = false;

    void finish([Object? error, StackTrace? stack]) {
      if (finished) return;
      finished = true;
      if (error != null && !streamController.isClosed) {
        streamController.addError(error, stack);
      }
      unawaited(subscription.cancel());
      if (!streamController.isClosed) {
        unawaited(streamController.close());
      }
    }

    final bodyStream = (timeout != null && timeout > Duration.zero)
        ? streamed.stream.timeout(
            timeout,
            onTimeout: (sink) {
              sink.addError(
                DioException.receiveTimeout(
                  timeout: timeout,
                  requestOptions: options,
                ),
              );
              sink.close();
            },
          )
        : streamed.stream;

    subscription = bodyStream.listen(
      (chunk) {
        if (streamController.isClosed) return;
        streamController.add(
          chunk is Uint8List ? chunk : Uint8List.fromList(chunk),
        );
      },
      onError: finish,
      onDone: finish,
      cancelOnError: true,
    );

    if (cancelFuture != null) {
      unawaited(cancelFuture.then((_) => finish()));
    }

    return ResponseBody(
      streamController.stream,
      streamed.statusCode,
      headers: responseHeaders,
      statusMessage: streamed.reasonPhrase,
      onClose: finish,
    );
  }

  void close() {
    if (_closed) return;
    _closed = true;
    final client = _client;
    _client = null;
    client?.close();
  }
}

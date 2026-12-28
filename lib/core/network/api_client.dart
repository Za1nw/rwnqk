import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter/foundation.dart';
import 'package:rwnaqk_frontend/core/constants/app_env.dart';
import 'package:rwnaqk_frontend/core/network/api_exceptions.dart';
import 'package:rwnaqk_frontend/core/network/api_http3_client.dart';
import 'package:rwnaqk_frontend/core/network/api_warm_connection.dart';
import 'package:rwnaqk_frontend/core/network/startup_http2.dart';
import 'package:rwnaqk_frontend/core/services/auth/auth_token_storage.dart';
import 'package:rwnaqk_frontend/core/services/auth/models/auth_session_state.dart'
    show AuthSessionStatus;
import 'package:rwnaqk_frontend/core/services/firebase/firebase_app_check_interceptor.dart';
import 'package:rwnaqk_frontend/core/services/firebase/firebase_app_check_service.dart';
import 'package:rwnaqk_frontend/core/services/firebase/firebase_remote_config_service.dart';
import 'package:rwnaqk_frontend/modules/auth/data/auth_endpoints.dart';
import 'package:rwnaqk_frontend/modules/notifications/data/notification_endpoints.dart';

/// سياسة التحكم بحقن التوكن في عميل الشبكة
enum TokenInjectionPolicy {
  /// مسموح بالحقن: الجلسة مصادقة رسمياً ومؤهلة لاستخدام التوكن
  allowed,

  /// ممنوع الحقن: الجلسة غير مصادقة، محظورة، ضيف، أو المسار عام
  denied,

  /// مجهول / خطأ: تعذر قراءة الحالة أو غياب الكولباك (Fail-Closed)
  unknown,
}

/// لقطة سياق الجلسة الموحدة للتحقق من حقن التوكن [SessionTokenContext]
@immutable
class SessionTokenContext {
  final TokenInjectionPolicy policy;
  final String? currentSessionToken;
  final int sessionGeneration;
  final AuthSessionStatus? sessionStatus;
  final bool isBanned;

  const SessionTokenContext({
    required this.policy,
    this.currentSessionToken,
    this.sessionGeneration = 0,
    this.sessionStatus,
    this.isBanned = false,
  });

  const SessionTokenContext.unknown()
    : policy = TokenInjectionPolicy.unknown,
      currentSessionToken = null,
      sessionGeneration = 0,
      sessionStatus = null,
      isBanned = false;

  const SessionTokenContext.denied({
    int generation = 0,
    AuthSessionStatus? status,
    bool banned = false,
  }) : policy = TokenInjectionPolicy.denied,
       currentSessionToken = null,
       sessionGeneration = generation,
       sessionStatus = status,
       isBanned = banned;
}

class _ApiIoAdapter extends IOHttpClientAdapter {
  _ApiIoAdapter(ApiWarmConnection? warm)
    : _http2 = warm == null ? null : StartupHttp2(warm),
      _http3 = ApiHttp3Client(),
      super(
        createHttpClient: () {
          final client = HttpClient()
            ..idleTimeout = const Duration(seconds: 30);
          return client;
        },
      );

  final StartupHttp2? _http2;
  final ApiHttp3Client _http3;

  @override
  void close({bool force = false}) {
    _http3.close();
    _http2?.close();
    super.close(force: force);
  }

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final timer = options.extra['_requestTimer'];
    if (kDebugMode && timer is Stopwatch) {
      options.extra['_dispatchMs'] = timer.elapsedMilliseconds;
    }
    options.extra['_protocol'] = 'http/1.1';
    final http3Enabled =
        FirebaseRemoteConfigService.instance.current.networkHttp3Enabled;
    final response =
        (http3Enabled ? await _http3.fetch(options, cancelFuture) : null) ??
        await _http2?.fetch(options, cancelFuture, body: requestStream) ??
        await super.fetch(options, requestStream, cancelFuture);
    // Dio receives a stream here. Body transfer and decoding happen later.
    if (kDebugMode && timer is Stopwatch) {
      options.extra['_headersMs'] = timer.elapsedMilliseconds;
    }
    return response;
  }
}

/// عميل اتصال شبكي موحد ونقي مبني على Dio
///
/// مستقل تماماً عن GetX أو أي إطار واجهات، ويوفر:
/// - إدراج توكن الجلسة تلقائياً وفق سياسة أمان صارمة واعية بالمصادقة
/// - تحويل استثناءات Dio إلى [ApiException] متوافقة مع Laravel
/// - دعم المفاتيح الآمنة مثل X-Idempotency-Key
/// - حماية كاملة من سباقات تبديل الحسابات والحظر واستعادة الجلسة
class ApiClient {
  ApiClient({
    Dio? dio,
    ApiWarmConnection? warmConnection,
    IAuthTokenStorage? tokenStorage,
    String? baseUrl,
    this.appCheckService,
    this.onUnauthorized,
    this.onUnauthorizedWithToken,
    this.onUnauthorizedWithDetails,
    this.onAccountBanned,
    this.onAppCheckFailed,
    this.onAppCheckException,
    this.onForceUpgradeRequired,
    this.onMaintenanceModeDetected,
    this.onSlowOrFailedRequest,
    this.getSessionGeneration,
    this.getSessionTokenContext,
  }) : _tokenStorage = tokenStorage ?? SecureAuthTokenStorage(),
       _startup = warmConnection != null {
    _dio =
        dio ??
        Dio(
          BaseOptions(
            baseUrl: baseUrl ?? AppEnv.apiBaseUrl,
            connectTimeout: Duration(seconds: AppEnv.apiTimeoutSeconds),
            receiveTimeout: Duration(seconds: AppEnv.apiTimeoutSeconds),
            sendTimeout: Duration(seconds: AppEnv.apiTimeoutSeconds),
            listFormat: ListFormat.multiCompatible,
            headers: const <String, dynamic>{
              'Accept': 'application/json',
              'Content-Type': 'application/json',
            },
          ),
        );

    if (dio == null && !kIsWeb) {
      _dio.httpClientAdapter = _ApiIoAdapter(warmConnection);
    }
    _setupInterceptors();
  }

  late final Dio _dio;
  bool _startup;
  Completer<void>? _homeReady;
  Timer? _homeTimeout;
  final IAuthTokenStorage _tokenStorage;
  final FirebaseAppCheckService? appCheckService;
  final void Function()? onUnauthorized;
  final void Function(String failedToken)? onUnauthorizedWithToken;
  final void Function(String? failedToken, int? sessionGeneration)?
  onUnauthorizedWithDetails;
  final void Function(Map<String, dynamic>? customerData, String? reason)?
  onAccountBanned;
  final void Function(String? reason)? onAppCheckFailed;
  final void Function(AppCheckException exception)? onAppCheckException;
  final void Function(String? message, int? minBuild, String? storeUrl)?
  onForceUpgradeRequired;
  final void Function(String? message, String? expectedEndIso)?
  onMaintenanceModeDetected;
  final void Function(
    String method,
    String path,
    int? statusCode,
    int durationMs,
  )?
  onSlowOrFailedRequest;
  final int? Function()? getSessionGeneration;
  final SessionTokenContext Function(RequestOptions options)?
  getSessionTokenContext;

  Dio get dio => _dio;

  /// التحقق الدقيق مما إذا كان المسار مسار مصادقة عام لا يتطلب توكن
  static bool isPublicAuthEndpoint(String method, String rawPath) {
    if (method.toUpperCase() != 'POST') return false;
    final cleanPath = Uri.tryParse(rawPath)?.path ?? rawPath;
    return cleanPath == AuthEndpoints.login ||
        cleanPath == AuthEndpoints.register ||
        cleanPath == AuthEndpoints.verifyRegistrationPhone ||
        cleanPath == AuthEndpoints.resendRegistrationOtp ||
        cleanPath == AuthEndpoints.requestPasswordReset ||
        cleanPath == AuthEndpoints.resetPassword;
  }

  /// التحقق الدقيق مما إذا كان المسار هو مسار التحقق الأولي auth/me
  static bool isMeEndpoint(String method, String rawPath) {
    if (method.toUpperCase() != 'GET') return false;
    final cleanPath = Uri.tryParse(rawPath)?.path ?? rawPath;
    return cleanPath == AuthEndpoints.me;
  }

  /// تطهير شامل لترويسات Authorization بحيادية تامة لحالة الأحرف
  void _sanitizeAuthorizationHeaders(RequestOptions options) {
    final authKeys = options.headers.keys
        .where((k) => k.toLowerCase() == 'authorization')
        .toList();
    for (final key in authKeys) {
      options.headers.remove(key);
    }
    options.extra.remove('requestToken');
  }

  void _recordTiming(RequestOptions options, Response<dynamic>? response) {
    final timer = options.extra.remove('_requestTimer');
    if (timer is! Stopwatch) return;
    final durationMs = timer.elapsedMilliseconds;
    final statusCode = response?.statusCode;
    final slowThresholdMs =
        FirebaseRemoteConfigService.instance.current.slowRequestThresholdMs;
    final isSlow = durationMs >= slowThresholdMs;
    final isServerError = statusCode != null && statusCode >= 500;
    final report = isSlow || isServerError;
    if (!report &&
        !(kDebugMode &&
            (isMeEndpoint(options.method, options.path) ||
                options.uri.path == NotificationEndpoints.cartReminder ||
                options.uri.path == homeBootstrapPath))) {
      return;
    }

    final method = options.method.toUpperCase();
    final path = options.uri.path;

    if (kDebugMode) {
      final sent = options.extra['_dispatchMs'];
      final headers = options.extra['_headersMs'];
      final lastData = options.extra['_lastDataMs'];
      final decode = lastData is int && headers is int
          ? ', bodyMs: ${lastData - headers}, afterBodyMs: ${durationMs - lastData}'
          : '';
      final phases = sent is int && headers is int
          ? ', prepareMs: $sent, toHeadersMs: ${headers - sent}, '
                'readDecodeMs: ${durationMs - headers}'
          : '';
      final timing = response?.headers['server-timing']?.join(',') ?? '';
      final metrics = RegExp(r'(?:^|,)\s*(api|laravel);dur=(\d+)\s*(?=,|$)')
          .allMatches(timing)
          .map((match) => ', ${match[1]}Ms: ${match[2]}')
          .join();
      debugPrint(
        '[HTTP Performance] {method: $method, path: $path, statusCode: $statusCode, durationMs: $durationMs$phases$decode$metrics, protocol: ${options.extra['_protocol'] ?? 'unknown'}}',
      );
    }

    if (!report) return;
    try {
      onSlowOrFailedRequest?.call(method, path, statusCode, durationMs);
    } catch (_) {
      // Monitoring failures must never affect API responses.
    }
  }

  void _setupInterceptors() {
    _dio.interceptors.add(
      QueuedInterceptorsWrapper(
        onRequest: (options, handler) async {
          options.extra['_requestTimer'] = Stopwatch()..start();
          options.extra.remove('_dispatchMs');
          options.extra.remove('_headersMs');
          options.extra.remove('_lastDataMs');
          // 1. تنظيف مسبق لبيانات الطلب لضمان عدم إعادة استخدام قيم قديمة من محاولات سابقة
          options.extra.remove('requestToken');
          options.extra.remove('requestSessionGeneration');

          // إرفاق ترويسات تعريف إصدار التطبيق لتمكين السيرفر من التحقق الأمني وبوابات التحديث
          final rcService = FirebaseRemoteConfigService.instance;
          options.headers['X-App-Version'] = rcService.appVersion;
          options.headers['X-App-Build'] = '${rcService.normalizedBuildNumber}';
          options.headers['X-App-Platform'] = kIsWeb
              ? 'web'
              : defaultTargetPlatform.name.toLowerCase();

          // 2. إذا كان الطلب مسار مصادقة عام: تجريد الترويسات وتمرير الطلب كطلب غير موثق
          if (isPublicAuthEndpoint(options.method, options.path)) {
            _sanitizeAuthorizationHeaders(options);
            if (AppEnv.enableDebugLogs && kDebugMode) {
              debugPrint(
                '[HTTP Request (Public Auth)] ${options.method} ${options.uri.path}',
              );
            }
            return handler.next(options);
          }

          // 3. استدعاء كولباك السياق بحماية Fail-Closed صارمة
          SessionTokenContext context;
          try {
            if (getSessionTokenContext != null) {
              context = getSessionTokenContext!(options);
            } else {
              context = const SessionTokenContext.unknown();
            }
          } catch (e, st) {
            debugPrint(
              '[ApiClient] Fail-closed: getSessionTokenContext threw exception: $e\n$st',
            );
            context = const SessionTokenContext.unknown();
          }

          // 4. تقييم السياسة: إذا لم تكن الجلسة مؤهلة صراحة، تجريد الترويسات وتمرير الطلب دون توكن
          if (context.policy != TokenInjectionPolicy.allowed) {
            _sanitizeAuthorizationHeaders(options);
            if (AppEnv.enableDebugLogs && kDebugMode) {
              debugPrint(
                '[HTTP Request (${context.policy.name})] ${options.method} ${options.uri.path}',
              );
            }
            return handler.next(options);
          }

          // 5. إذا كانت السياسة allowed: التقاط جيل الجلسة الأولي وتحديد التوكن
          final initialGen = context.sessionGeneration;
          String? tokenToInject = context.currentSessionToken?.trim();

          // إذا لم يتوفر التوكن في سياق الذاكرة، قراءته من التخزين كخيار احتياطي
          if (tokenToInject == null || tokenToInject.isEmpty) {
            try {
              final diskToken = await _tokenStorage.readToken();
              tokenToInject = diskToken?.trim();
            } catch (e, st) {
              debugPrint(
                '[ApiClient] Error reading storage for allowed request: $e\n$st',
              );
              _sanitizeAuthorizationHeaders(options);
              return handler.next(options);
            }
          }

          // 6. التحقق البعدي المزدوج لمنع حالات السباق وتبدل الحسابات (Post-Verification Double-Check)
          SessionTokenContext postContext;
          try {
            if (getSessionTokenContext != null) {
              postContext = getSessionTokenContext!(options);
            } else {
              postContext = const SessionTokenContext.unknown();
            }
          } catch (e, st) {
            debugPrint(
              '[ApiClient] Fail-closed: post-verification check threw exception: $e\n$st',
            );
            _sanitizeAuthorizationHeaders(options);
            return handler.next(options);
          }

          final isSameGen = postContext.sessionGeneration == initialGen;
          final isStillAllowed =
              postContext.policy == TokenInjectionPolicy.allowed;
          final isTokenValid =
              tokenToInject != null && tokenToInject.isNotEmpty;
          final isMatchingToken =
              postContext.currentSessionToken == null ||
              postContext.currentSessionToken!.trim().isEmpty ||
              postContext.currentSessionToken!.trim() == tokenToInject;

          if (!isSameGen ||
              !isStillAllowed ||
              !isTokenValid ||
              !isMatchingToken) {
            debugPrint(
              '[ApiClient] Generation/Session race prevented: initialGen=$initialGen, '
              'postGen=${postContext.sessionGeneration}, policy=${postContext.policy.name}. Token withheld.',
            );
            _sanitizeAuthorizationHeaders(options);
            return handler.next(options);
          }

          // 7. إرفاق التوكن المعتمد فقط وتطهير أي ترويسة قديمة أو غير مطابقة
          _sanitizeAuthorizationHeaders(options);
          options.headers['Authorization'] = 'Bearer $tokenToInject';
          options.extra['requestToken'] = tokenToInject;
          options.extra['requestSessionGeneration'] = initialGen;

          if (AppEnv.enableDebugLogs && kDebugMode) {
            debugPrint(
              '[HTTP Request (Authenticated)] ${options.method} ${options.uri.path}',
            );
          }

          return handler.next(options);
        },
        onResponse: (response, handler) {
          _recordTiming(response.requestOptions, response);
          if (AppEnv.enableDebugLogs && kDebugMode) {
            debugPrint(
              '[HTTP Response] ${response.statusCode} ${response.requestOptions.uri}',
            );
          }
          return handler.next(response);
        },
        onError: (DioException error, handler) {
          _recordTiming(error.requestOptions, error.response);
          if (kDebugMode &&
              (error.type == DioExceptionType.connectionTimeout ||
                  error.type == DioExceptionType.sendTimeout ||
                  error.type == DioExceptionType.receiveTimeout ||
                  error.type == DioExceptionType.connectionError)) {
            debugPrint(
              '[HTTP Transport Error] ${error.requestOptions.method} '
              '${error.requestOptions.uri.path} type=${error.type.name}',
            );
          }
          if (error.error is! ApiException && CancelToken.isCancel(error)) {
            return handler.next(error);
          }
          final mappedException = _mapDioException(error);

          return handler.reject(
            DioException(
              requestOptions: error.requestOptions,
              response: error.response,
              type: error.type,
              error: mappedException,
            ),
          );
        },
      ),
    );

    // ربط معترض Firebase App Check عند تفعيله في الإعدادات وعدم إيقافه بمفتاح الطوارئ عن بُعد
    if (AppEnv.enableAppCheck &&
        FirebaseRemoteConfigService.instance.current.appCheckClientEnabled) {
      FirebaseAppCheckInterceptor.attach(_dio, appCheckService);
    }
  }

  ApiException _mapDioException(DioException error) {
    if (error.error is AppCheckException) {
      final appCheckEx = error.error as AppCheckException;
      onAppCheckException?.call(appCheckEx);
      onAppCheckFailed?.call(appCheckEx.message);
      return appCheckEx;
    }
    if (error.error is ApiException) {
      return error.error as ApiException;
    }

    final response = error.response;
    final statusCode = response?.statusCode;
    final data = response?.data;

    String errorMessage = 'حدث خطأ غير متوقع في الاتصال';
    if (data is Map<String, dynamic> && data['message'] is String) {
      errorMessage = data['message'] as String;
    }

    switch (statusCode) {
      case 401:
        final isPublicAuth = isPublicAuthEndpoint(
          error.requestOptions.method,
          error.requestOptions.path,
        );

        final authHeader =
            error.requestOptions.headers['Authorization'] as String?;
        final failedToken =
            (authHeader != null && authHeader.startsWith('Bearer '))
            ? authHeader.substring(7).trim()
            : error.requestOptions.extra['requestToken'] as String?;
        final requestGen =
            error.requestOptions.extra['requestSessionGeneration'] as int?;

        // استدعاء معالجات انتهاء الجلسة فقط للطلبات الخاصة التي حملت توكناً مصادقاً فعلياً
        if (!isPublicAuth && failedToken != null && failedToken.isNotEmpty) {
          if (onUnauthorizedWithDetails != null) {
            onUnauthorizedWithDetails?.call(failedToken, requestGen);
          } else if (onUnauthorizedWithToken != null) {
            onUnauthorizedWithToken?.call(failedToken);
          } else {
            onUnauthorized?.call();
          }
        }
        return UnauthorizedException(
          message: errorMessage,
          statusCode: 401,
          rawResponse: data,
        );

      case 403:
        if (data is Map<String, dynamic>) {
          if (data['error_code'] == 'ACCOUNT_BANNED' ||
              data['error_code'] == 'ACCOUNT_UNAVAILABLE' ||
              data['is_banned'] == true) {
            final customerData = data['customer'] is Map<String, dynamic>
                ? data['customer'] as Map<String, dynamic>
                : null;
            onAccountBanned?.call(customerData, errorMessage);
            return AccountBannedException(
              message: errorMessage,
              statusCode: 403,
              rawResponse: data,
              customerData: customerData,
            );
          }

          // تمييز خطأ App Check الحصري من السيرفر
          if (data['error_code'] == 'APP_CHECK_INVALID_TOKEN') {
            const message = 'تعذّر التحقق من أمان التطبيق، يرجى إعادة المحاولة';
            final diagId = error.requestOptions.extra['app_check_diag_id']
                ?.toString();
            final appCheckEx = AppCheckException(
              message: message,
              statusCode: 403,
              rawResponse: data,
              errorCode: 'APP_CHECK_INVALID_TOKEN',
              isLocal: false,
              diagnosticId: diagId,
              errorStage: 'API_403_RESPONSE',
              retryCount:
                  error.requestOptions.extra['app_check_retried'] == true
                  ? 1
                  : 0,
            );
            onAppCheckException?.call(appCheckEx);
            onAppCheckFailed?.call(message);
            return appCheckEx;
          }
        }
        final hasServerMessage =
            data is Map<String, dynamic> &&
            data['message'] is String &&
            (data['message'] as String).trim().isNotEmpty;
        return ForbiddenException(
          message: hasServerMessage
              ? errorMessage
              : 'ليس لديك صلاحية للوصول إلى هذا المورد',
          statusCode: 403,
          rawResponse: data,
        );

      case 404:
        return NotFoundException(
          message: errorMessage,
          statusCode: 404,
          rawResponse: data,
        );

      case 422:
        final parsedErrors = <String, List<String>>{};
        if (data is Map<String, dynamic> && data['errors'] is Map) {
          final rawErrors = data['errors'] as Map<dynamic, dynamic>;
          rawErrors.forEach((key, value) {
            if (value is List) {
              parsedErrors[key.toString()] = value
                  .map((e) => e.toString())
                  .toList();
            } else if (value != null) {
              parsedErrors[key.toString()] = [value.toString()];
            }
          });
        }
        return ValidationException(
          message: errorMessage,
          errors: parsedErrors,
          rawResponse: data,
        );

      case 426:
        int? minBuild;
        String? storeUrl;
        if (data is Map<String, dynamic>) {
          final rawMin = data['min_required_build'];
          minBuild = rawMin is int
              ? rawMin
              : int.tryParse(rawMin?.toString() ?? '');
          storeUrl = data['store_url']?.toString();
        }
        onForceUpgradeRequired?.call(errorMessage, minBuild, storeUrl);
        return UpgradeRequiredException(
          message: errorMessage,
          statusCode: 426,
          rawResponse: data,
          minRequiredBuild: minBuild,
          storeUrl: storeUrl,
        );

      case 429:
        return RateLimitException(
          message: errorMessage,
          statusCode: 429,
          rawResponse: data,
        );

      default:
        if (statusCode == 503 &&
            data is Map<String, dynamic> &&
            (data['error_code'] == 'MAINTENANCE_MODE' ||
                data['maintenance'] == true)) {
          final eta = data['expected_end_iso']?.toString();
          onMaintenanceModeDetected?.call(errorMessage, eta);
          return MaintenanceModeException(
            message: errorMessage,
            statusCode: 503,
            rawResponse: data,
            expectedEndIso: eta,
          );
        }

        if (statusCode != null && statusCode >= 500 && statusCode < 600) {
          final serverMsg =
              (statusCode == 502 || statusCode == 503 || statusCode == 504)
              ? 'الخادم غير متاح أو متأخر مؤقتاً ($statusCode)، يرجى المحاولة بعد قليل'
              : 'حدث خطأ داخلي في الخادم ($statusCode)، يرجى المحاولة لاحقاً';
          return ServerException(
            message: serverMsg,
            statusCode: statusCode,
            rawResponse: data,
          );
        }

        if (error.type == DioExceptionType.connectionTimeout ||
            error.type == DioExceptionType.sendTimeout ||
            error.type == DioExceptionType.receiveTimeout ||
            error.error is TimeoutException) {
          return NetworkException(
            message: 'انتهت مهلة الاتصال بالخادم، يرجى التحقق من سرعة الإنترنت والمحاولة مرة أخرى',
            statusCode: statusCode,
            rawResponse: data,
          );
        }

        if (error.type == DioExceptionType.badCertificate) {
          return NetworkException(
            message: 'تعذر تأمين الاتصال بالخادم (شهادة الأمان غير صالحة)',
            statusCode: statusCode,
            rawResponse: data,
          );
        }

        if (error.type == DioExceptionType.connectionError ||
            error.error is SocketException ||
            error.error is HandshakeException) {
          final rawText = '${error.error ?? ''} ${error.message ?? ''}'
              .toLowerCase();
          final isOfflineOrDns =
              rawText.contains('failed host lookup') ||
              rawText.contains('network is unreachable') ||
              rawText.contains('no address associated') ||
              rawText.contains('software caused connection abort');
          return NetworkException(
            message: isOfflineOrDns
                ? 'لا يوجد اتصال بالإنترنت، يرجى التحقق من الشبكة والمحاولة مرة أخرى'
                : 'تعذر الوصول إلى الخادم حالياً، يرجى التأكد من الاتصال والمحاولة لاحقاً',
            statusCode: statusCode,
            rawResponse: data,
          );
        }

        return ApiException(
          message: errorMessage,
          statusCode: statusCode,
          rawResponse: data,
        );
    }
  }

  Never _handleDioException(DioException e) {
    if (e.error is! ApiException && CancelToken.isCancel(e)) {
      throw e;
    }
    if (e.error is ApiException) {
      throw e.error as ApiException;
    }
    throw _mapDioException(e);
  }

  // Helper Request Methods
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) async {
    try {
      final gate = _homeReady;
      if (gate != null && secondaryReads.contains(path)) {
        final generation = getSessionGeneration?.call();
        if (cancelToken == null) {
          await gate.future;
        } else {
          await Future.any<void>([gate.future, cancelToken.whenCancel]);
          if (cancelToken.isCancelled) throw cancelToken.cancelError!;
        }
        if (generation != getSessionGeneration?.call()) {
          throw DioException.requestCancelled(
            requestOptions: RequestOptions(path: path),
            reason: 'Session changed during startup',
          );
        }
      }
      final response = await _dio.get<T>(
        path,
        queryParameters: queryParameters,
        options: options,
        cancelToken: cancelToken,
      );
      if (_startup && path == AuthEndpoints.me && response.statusCode == 200) {
        _startup = false;
        _homeReady = Completer<void>();
        // A deep link can bypass Home. Bound the wait for secondary reads.
        _homeTimeout = Timer(const Duration(milliseconds: 1500), _releaseHome);
      }
      return response;
    } on DioException catch (e) {
      _handleDioException(e);
    } finally {
      if (path == homeBootstrapPath) {
        _startup = false;
        _releaseHome();
      }
    }
  }

  void _releaseHome() {
    _homeTimeout?.cancel();
    _homeReady?.complete();
    _homeReady = null;
  }

  void dispose() {
    _releaseHome();
    _dio.close(force: true);
  }

  Future<Response<T>> post<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) async {
    try {
      return await _dio.post<T>(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
        cancelToken: cancelToken,
      );
    } on DioException catch (e) {
      _handleDioException(e);
    }
  }

  Future<Response<T>> put<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) async {
    try {
      return await _dio.put<T>(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
        cancelToken: cancelToken,
      );
    } on DioException catch (e) {
      _handleDioException(e);
    }
  }

  Future<Response<T>> patch<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) async {
    try {
      return await _dio.patch<T>(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
        cancelToken: cancelToken,
      );
    } on DioException catch (e) {
      _handleDioException(e);
    }
  }

  Future<Response<T>> delete<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) async {
    try {
      return await _dio.delete<T>(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
        cancelToken: cancelToken,
      );
    } on DioException catch (e) {
      _handleDioException(e);
    }
  }

  /// رفع ملف وسائط (مثل صورة سند التحويل البنكي)
  Future<Response<T>> uploadFile<T>(
    String path, {
    required String filePath,
    required String fieldName,
    Map<String, dynamic>? extraData,
    String? fileName,
    String? idempotencyKey,
    CancelToken? cancelToken,
    ProgressCallback? onSendProgress,
  }) async {
    try {
      final multipartFile = await MultipartFile.fromFile(
        filePath,
        filename: fileName,
      );

      final map = <String, dynamic>{fieldName: multipartFile, ...?extraData};

      final formData = FormData.fromMap(map);

      final headers = <String, dynamic>{
        if (idempotencyKey != null && idempotencyKey.isNotEmpty)
          'X-Idempotency-Key': idempotencyKey,
      };

      return await _dio.post<T>(
        path,
        data: formData,
        options: Options(headers: headers),
        cancelToken: cancelToken,
        onSendProgress: onSendProgress,
      );
    } on DioException catch (e) {
      _handleDioException(e);
    }
  }
}

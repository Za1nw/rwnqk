import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/constants/app_env.dart';
import 'package:rwnaqk_frontend/core/routing/app_nav.dart';
import 'package:rwnaqk_frontend/core/services/auth/models/auth_session_state.dart';
import 'package:rwnaqk_frontend/core/services/firebase/firebase_providers.dart';
import 'package:rwnaqk_frontend/routes/app_routes.dart';

/// مزود خدمة استقبال الروابط العميقة للمنتجات [AppDeepLinkService].
final appDeepLinkServiceProvider = Provider<AppDeepLinkService>((ref) {
  final service = AppDeepLinkService();
  ref.onDispose(service.dispose);
  return service;
});

/// خدمة مستقلة لاستقبال روابط مشاركة المنتجات (`https://rwnqk.com/p/{share_code}`)
/// ودعم Cold Start وحالتي Foreground / Background دون تغيير معمارية التنقل.
class AppDeepLinkService {
  AppDeepLinkService({AppLinks? appLinks}) : _appLinks = appLinks ?? AppLinks();

  static final RegExp _shareCodeRegex = RegExp(r'^[A-Za-z0-9]{12}$');
  static final RegExp _digitsOnlyRegex = RegExp(r'^\d+$');

  static const Set<String> _allowedHosts = {'rwnqk.com', 'www.rwnqk.com'};

  final AppLinks _appLinks;
  StreamSubscription<Uri>? _linkSubscription;

  String? _pendingShareCode;
  String? _suppressedInitialReplayCode;
  String? _lastHandledCode;
  DateTime? _lastHandledAt;
  DateTime? _listeningStartedAt;
  bool _initialized = false;

  @visibleForTesting
  String? get pendingShareCode => _pendingShareCode;

  /// استخراج share_code المنتج (12 حرفاً/رقماً) من رابط المشاركة العام فقط؛ يعيد `null` للروابط غير الصالحة.
  static String? extractShareCodeFromUri(Uri? uri) {
    if (uri == null) return null;

    final scheme = uri.scheme.toLowerCase();
    final host = uri.host.toLowerCase();

    final isProdMatch = scheme == 'https' && _allowedHosts.contains(host);
    final configuredDevHost = Uri.tryParse(AppEnv.webBaseUrl)?.host
        .toLowerCase();
    final isDevLocalHost =
        host == '10.0.2.2' ||
        host == 'localhost' ||
        host == '127.0.0.1' ||
        (configuredDevHost != null &&
            configuredDevHost.isNotEmpty &&
            !_allowedHosts.contains(configuredDevHost) &&
            host == configuredDevHost);
    final isDevAllowed =
        !kReleaseMode &&
        AppEnv.isDevelopment &&
        (scheme == 'https' || scheme == 'http') &&
        isDevLocalHost;

    if (!isProdMatch && !isDevAllowed) {
      return null;
    }

    final segments = uri.pathSegments
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();

    if (segments.length < 2 || segments[0] != 'p') {
      return null;
    }

    final candidate = segments[1];
    if (!_shareCodeRegex.hasMatch(candidate) ||
        _digitsOnlyRegex.hasMatch(candidate)) {
      return null;
    }

    return candidate;
  }

  /// التقاط الرابط الأولي أثناء بدء التطبيق (Cold Start) دون تنفيذ تنقل مبكر.
  Future<void> captureInitialLink() async {
    if (_initialized) return;
    _initialized = true;

    try {
      final initialUri = await _appLinks.getInitialLink();
      debugPrint('[AppDeepLinkService] Initial link: $initialUri');
      final code = extractShareCodeFromUri(initialUri);
      if (code != null) {
        _pendingShareCode = code;
      }
    } catch (e) {
      debugPrint('[AppDeepLinkService] Initial link capture error: $e');
    }
  }

  /// بدء الاستماع للروابط الواردة أثناء عمل التطبيق (Foreground / Background).
  void startListening({required AuthSessionState Function() readSession}) {
    if (_linkSubscription != null) return;
    _listeningStartedAt = DateTime.now();
    _linkSubscription = _appLinks.uriLinkStream.listen(
      (uri) {
        debugPrint('[AppDeepLinkService] Incoming link: $uri');
        final code = extractShareCodeFromUri(uri);
        if (code == null) return;

        // Ignore the cold-start initial link if app_links replays it on listen.
        final startedAt = _listeningStartedAt;
        if (_suppressedInitialReplayCode == code &&
            startedAt != null &&
            DateTime.now().difference(startedAt) < const Duration(seconds: 2)) {
          _suppressedInitialReplayCode = null;
          return;
        }
        _suppressedInitialReplayCode = null;

        _navigateToProduct(code, readSession());
      },
      onError: (Object error) {
        debugPrint('[AppDeepLinkService] Stream error: $error');
      },
    );
  }

  /// استهلاك رمز المشاركة المعلّق مرة واحدة إذا كانت الجلسة تسمح بفتح المنتج مباشرة عند الإقلاع.
  String? takePendingShareCode(AuthSessionState session) {
    final pending = _pendingShareCode;
    if (pending == null || !_canOpenPublicProduct(session)) {
      return null;
    }
    _pendingShareCode = null;
    _suppressedInitialReplayCode = pending;
    _lastHandledCode = pending;
    _lastHandledAt = DateTime.now();
    return pending;
  }

  /// تنفيذ التنقل المعلق مرة واحدة فقط بعد جاهزية الـ Navigator وحالة الجلسة.
  void consumePendingNavigation(AuthSessionState session) {
    final pending = _pendingShareCode;
    if (pending == null) return;

    if (!_canOpenPublicProduct(session)) {
      return;
    }

    if (appNavigatorKey.currentState == null) {
      return;
    }

    _pendingShareCode = null;
    _navigateToProduct(pending, session);
  }

  bool _canOpenPublicProduct(AuthSessionState session) {
    final rcService = FirebaseRemoteConfigService.instance;
    if (rcService.current.maintenanceModeEnabled ||
        rcService.updateStatus == AppUpdateStatus.forceUpdateRequired) {
      return false;
    }
    return switch (session.status) {
      AuthSessionStatus.banned || AuthSessionStatus.appCheckFailed => false,
      _ => true,
    };
  }

  void _navigateToProduct(String shareCode, AuthSessionState session) {
    if (!_canOpenPublicProduct(session)) return;
    if (AppNav.currentRoute == AppRoutes.product &&
        AppNav.currentArguments == shareCode) {
      return;
    }
    if (appNavigatorKey.currentState == null) {
      _pendingShareCode = shareCode;
      return;
    }

    final now = DateTime.now();
    if (_lastHandledCode == shareCode &&
        _lastHandledAt != null &&
        now.difference(_lastHandledAt!) < const Duration(seconds: 2)) {
      return;
    }

    _lastHandledCode = shareCode;
    _lastHandledAt = now;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      AppNav.toNamed(AppRoutes.product, arguments: shareCode);
    });
  }

  void dispose() {
    _linkSubscription?.cancel();
    _linkSubscription = null;
  }
}

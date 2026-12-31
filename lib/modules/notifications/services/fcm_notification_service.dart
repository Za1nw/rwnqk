import 'dart:async';
import 'dart:collection';

import 'package:dio/dio.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/constants/local_storage_keys.dart';
import 'package:rwnaqk_frontend/core/di/core_providers.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart'
    show sharedPreferencesInstanceProvider;
import 'package:rwnaqk_frontend/core/routing/app_nav.dart';
import 'package:rwnaqk_frontend/core/network/api_exceptions.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rwnaqk_frontend/core/services/firebase/firebase_messaging_service.dart';
import 'package:rwnaqk_frontend/core/services/firebase/firebase_remote_config_service.dart';
import 'package:rwnaqk_frontend/core/utils/app_notifier.dart';
import 'package:rwnaqk_frontend/modules/home/providers/home_providers.dart';
import 'package:rwnaqk_frontend/modules/cart/providers/cart_providers.dart';
import 'package:rwnaqk_frontend/routes/app_routes.dart';

import '../data/models/app_notification_item.dart';
import '../providers/notifications_providers.dart';
import '../widgets/in_app_notification_banner.dart';
import '../widgets/notification_details_dialog.dart';
import 'notification_navigation_handler.dart';

final fcmNotificationServiceProvider = Provider<FcmNotificationService>((ref) {
  final service = FcmNotificationService(ref);
  ref.onDispose(service.dispose);
  return service;
});

class FcmNotificationService {
  FcmNotificationService(
    this.ref, {
    FirebaseMessagingService? firebase,
    bool Function()? firebaseAvailable,
    this.crashlytics,
  }) : _firebase = firebase ?? FirebaseMessagingService.instance,
       _firebaseAvailable =
           firebaseAvailable ?? (() => Firebase.apps.isNotEmpty) {
    navigation = NotificationNavigationHandler(
      authorize: (id) => _verifyNotification(id, userInitiated: true),
      resolve: _resolve,
      open: _open,
      sessionKey: _sessionKey,
    );
  }
  final Ref ref;
  late final NotificationNavigationHandler navigation;
  final FirebaseMessagingService _firebase;
  final FirebaseCrashlytics? crashlytics;
  final bool Function() _firebaseAvailable;
  final LinkedHashSet<String> _foregroundSeen = LinkedHashSet();
  final Set<String> _foregroundInFlight = {};
  AppNotificationItem? _pending;
  String? _registeredToken;
  String? _registeredSession;
  String? _subscribedTopicsToken;
  String? _lastCartReminderSession;
  bool? _lastCartReminderHasItems;
  bool _started = false;
  bool _stopping = false;
  String? _logoutSession;
  bool _disposed = false;
  Timer? _tokenRetryTimer;
  int _tokenRetryCount = 0;
  String? _tokenRetrySession;
  Future<void> _sync = Future.value();

  static const Duration _tokenResyncInterval = Duration(days: 7);

  SharedPreferences? get _prefs {
    if (_disposed || !ref.mounted) return null;
    return ref.read(sharedPreferencesInstanceProvider);
  }

  String? _customerId() {
    if (_disposed || !ref.mounted) return null;
    final session = ref.read(authSessionProvider);
    return session.isVerifiedAuthenticated ? session.customerId : null;
  }

  String? _sessionKey() {
    if (_disposed || !ref.mounted) return null;
    final session = ref.read(authSessionProvider);
    return session.isVerifiedAuthenticated
        ? '${session.customerId}:${session.sessionGeneration}'
        : null;
  }

  void start() {
    if (_started || !_firebaseAvailable()) return;
    _started = true;
    _firebase.onForegroundNotification = (message) =>
        supervise(() => _foreground(message));
    _firebase.onNotificationOpened = (message) => supervise(() async {
      final item = _fromMessage(message);
      if (_sessionKey() == null) {
        _pending = item;
        return;
      }
      await openItem(item);
    }, visible: true);
    _firebase.registerBackendTokenSync((token) => synchronize(token: token));
    _firebase.drainPendingOpens();
  }

  @visibleForTesting
  AppNotificationItem fromMessage(RemoteMessage message) =>
      _fromMessage(message);

  AppNotificationItem _fromMessage(RemoteMessage message) =>
      AppNotificationItem.fromJson({
        ...message.data,
        'title': message.notification?.title ?? message.data['title'] ?? '',
        'body': message.notification?.body ?? message.data['body'] ?? '',
      });

  List<String> get _publicTopics =>
      FirebaseRemoteConfigService.instance.current.fcmPublicTopics;

  bool _isTokenAlreadyRegistered(
    String deviceToken,
    String session,
    String? customerId,
  ) {
    if (_registeredToken == deviceToken && _registeredSession == session) {
      return true;
    }
    final prefs = _prefs;
    if (prefs == null || customerId == null || customerId.isEmpty) {
      return false;
    }
    final savedToken = prefs.getString(LocalStorageKeys.fcmRegisteredToken);
    final savedCustomerId = prefs.getString(
      LocalStorageKeys.fcmRegisteredCustomerId,
    );
    final savedAtMs = prefs.getInt(LocalStorageKeys.fcmRegisteredAtMs);
    if (savedToken != deviceToken ||
        savedCustomerId != customerId ||
        savedAtMs == null) {
      return false;
    }
    final age = DateTime.now().millisecondsSinceEpoch - savedAtMs;
    if (age < 0 || age >= _tokenResyncInterval.inMilliseconds) {
      return false;
    }
    _registeredToken = deviceToken;
    _registeredSession = session;
    return true;
  }

  Future<void> _persistRegisteredToken(
    String deviceToken,
    String? customerId,
  ) async {
    final prefs = _prefs;
    if (prefs == null || customerId == null || customerId.isEmpty) return;
    await prefs.setString(LocalStorageKeys.fcmRegisteredToken, deviceToken);
    await prefs.setString(LocalStorageKeys.fcmRegisteredCustomerId, customerId);
    await prefs.setInt(
      LocalStorageKeys.fcmRegisteredAtMs,
      DateTime.now().millisecondsSinceEpoch,
    );
  }

  Future<void> _clearPersistedTokenRegistration({
    bool clearPublicTopics = false,
  }) async {
    final prefs = _prefs;
    if (prefs == null) return;
    await prefs.remove(LocalStorageKeys.fcmRegisteredToken);
    await prefs.remove(LocalStorageKeys.fcmRegisteredCustomerId);
    await prefs.remove(LocalStorageKeys.fcmRegisteredAtMs);
    if (clearPublicTopics) {
      await prefs.remove(LocalStorageKeys.fcmPublicTopicsToken);
    }
  }

  Future<void> _subscribeToPublicTopics(String deviceToken) async {
    if (kIsWeb) return;
    if (_subscribedTopicsToken == deviceToken) return;
    final prefs = _prefs;
    if (prefs?.getString(LocalStorageKeys.fcmPublicTopicsToken) ==
        deviceToken) {
      _subscribedTopicsToken = deviceToken;
      return;
    }
    var allSucceeded = true;
    for (final topic in _publicTopics) {
      if (_disposed || _stopping) return;
      try {
        await _firebase.messaging
            .subscribeToTopic(topic)
            .timeout(const Duration(seconds: 10));
        debugPrint('[FCM] Subscribed to topic: $topic');
      } catch (error, stack) {
        allSucceeded = false;
        // Keep the subscription unconfirmed so the next resume/token sync
        // retries it. A handled topic failure must not enter the fatal handler.
        await _reportTopicFailure(error, stack, topic);
      }
    }
    if (allSucceeded) {
      _subscribedTopicsToken = deviceToken;
      await prefs?.setString(
        LocalStorageKeys.fcmPublicTopicsToken,
        deviceToken,
      );
    }
  }

  Future<void> _reportTopicFailure(
    Object error,
    StackTrace stack,
    String topic,
  ) async {
    try {
      await (crashlytics ?? FirebaseCrashlytics.instance).recordError(
        error,
        stack,
        reason: 'FCM public topic subscription failed; retry on next sync.',
        information: ['topic: $topic'],
        fatal: false,
      );
    } catch (reportError) {
      // Diagnostics must not prevent backend registration or a later retry.
      // Avoid logging exception messages, which may contain device identifiers.
      debugPrint(
        '[FCM] Topic subscription failed (${error.runtimeType}); '
        'non-fatal reporting unavailable (${reportError.runtimeType}). '
        'Subscription remains pending until the next sync.',
      );
    }
  }

  /// Serialized with logout so no registration can overtake current-device removal.
  Future<void> synchronize({String? token}) {
    final work = _sync.then((_) async {
      if (_disposed || _stopping || !_firebaseAvailable()) return;
      final session = _sessionKey();
      if (_tokenRetrySession != session) {
        _resetTokenRetry();
        _tokenRetrySession = session;
      }
      if (session == null) {
        final prefs = _prefs;
        final hadPersistedToken =
            prefs?.getString(LocalStorageKeys.fcmRegisteredToken) != null;
        if (_registeredToken != null || hadPersistedToken) {
          // A forced session expiry cannot call the authenticated removal API.
          // Revoke the device registration so it cannot receive private pushes.
          await _firebase.deleteToken();
          _registeredToken = null;
          _subscribedTopicsToken = null;
          await _clearPersistedTokenRegistration(clearPublicTopics: true);
        }
        _registeredSession = null;
        final guestToken = token ?? await _firebase.getDeviceToken();
        if (guestToken == null) {
          _scheduleTokenRetry(null);
          return;
        }
        _resetTokenRetry();
        if (_disposed || _stopping || _sessionKey() != null) return;
        await _subscribeToPublicTopics(guestToken);
        return;
      }
      final customerId = _customerId();
      final deviceToken = token ?? await _firebase.getDeviceToken();
      if (deviceToken == null) {
        _registeredSession = null;
        _scheduleTokenRetry(session);
        return;
      }
      _resetTokenRetry();
      if (_sessionKey() != session || _stopping) return;
      // Subscribe to public topics independently so general/offer pushes still work
      // even if backend token registration is temporarily unavailable.
      await _subscribeToPublicTopics(deviceToken);
      if (_sessionKey() != session || _stopping) return;
      if (!_isTokenAlreadyRegistered(deviceToken, session, customerId)) {
        await ref
            .read(notificationsRepositoryProvider)
            .registerToken(
              deviceToken,
              kIsWeb ? 'web' : defaultTargetPlatform.name.toLowerCase(),
            );
        if (_sessionKey() != session || _stopping) return;
        _registeredToken = deviceToken;
        _registeredSession = session;
        await _persistRegisteredToken(deviceToken, customerId);
      }
    });
    // Keep the serial chain usable after failure; the returned future still reports the error.
    _sync = work.then<void>(
      (_) {},
      onError: (Object error, StackTrace stack) {
        // The original future reports to its caller; reset registration for a later retry.
        _registeredSession = null;
      },
    );
    return work;
  }

  Future<void> beforeLogout() async {
    _resetTokenRetry();
    _logoutSession = _sessionKey();
    _stopping = true;
    try {
      await _sync;
      if (!_firebaseAvailable()) return;
      final token =
          _registeredToken ??
          _prefs?.getString(LocalStorageKeys.fcmRegisteredToken) ??
          await _firebase.getDeviceToken();
      try {
        if (token != null && _sessionKey() != null) {
          await ref.read(notificationsRepositoryProvider).removeToken(token);
        }
      } finally {
        // Even if the API is offline, revoke the old token on this device so
        // private pushes stop and the next login fetches a fresh token, while
        // keeping public topics active for guest/logged-out broadcasts.
        await _firebase.deleteToken();
        await _clearPersistedTokenRegistration(clearPublicTopics: true);
      }
    } finally {
      _registeredSession = null;
      _registeredToken = null;
      _subscribedTopicsToken = null;
      _lastCartReminderSession = null;
      _lastCartReminderHasItems = null;
      _pending = null;
      _foregroundSeen.clear();
    }
  }

  Future<void> sessionChanged() async {
    final currentSession = _sessionKey();
    if (currentSession != _logoutSession || currentSession == null) {
      _stopping = false;
    }
    start();
    final pending = _pending;
    if (pending != null && currentSession != null) {
      _pending = null;
      await openItem(pending);
    }
    await synchronize();
  }

  Future<void> syncCartReminder() async {
    if (!FirebaseRemoteConfigService.instance.current.fcmCartReminderEnabled) {
      return;
    }
    final session = _sessionKey();
    if (session == null || _stopping) return;
    final hasItems = ref.read(cartProvider).isNotEmpty;
    if (_lastCartReminderSession == session &&
        _lastCartReminderHasItems == hasItems) {
      return;
    }
    await ref
        .read(notificationsRepositoryProvider)
        .syncCartReminder(hasItems: hasItems);
    if (_sessionKey() == session && !_stopping) {
      _lastCartReminderSession = session;
      _lastCartReminderHasItems = hasItems;
    }
  }

  @visibleForTesting
  Future<void> handleForeground(RemoteMessage message) => _foreground(message);

  // Laravel scopes the lookup to eligible notifications. A stale push or a
  // different account can legitimately receive 404 for the original ID.
  Future<AppNotificationItem?> _verifyNotification(
    int id, {
    required bool userInitiated,
  }) async {
    final session = _sessionKey();
    if (session == null) return null;
    try {
      return await ref.read(notificationsRepositoryProvider).get(id);
    } on NotFoundException {
      if (_sessionKey() != session) return null;
      if (kDebugMode) debugPrint('[FCM] Notification unavailable (404).');
      if (userInitiated) {
        ref.invalidate(notificationsProvider);
        AppNotifier.info(Tk.notificationUnavailable);
      }
      return null;
    }
  }

  Future<void> _foreground(RemoteMessage message) async {
    final session = _sessionKey();
    if (session == null) return;
    final item = _fromMessage(message);
    final key = '$session:${item.uuid}';
    if (_foregroundSeen.contains(key) || !_foregroundInFlight.add(key)) return;
    try {
      final verified = await _verifyNotification(item.id, userInitiated: false);
      if (verified == null ||
          _sessionKey() != session ||
          verified.uuid != item.uuid) {
        return;
      }
      ref.invalidate(notificationsProvider);
      _foregroundSeen.add(key);
      if (_foregroundSeen.length > 200) {
        _foregroundSeen.remove(_foregroundSeen.first);
      }
      InAppNotificationBanner.show(
        verified,
        onTap: () => supervise(() => openItem(verified), visible: true),
      );
    } finally {
      _foregroundInFlight.remove(key);
    }
  }

  Future<void> openItem(
    AppNotificationItem item, {
    bool fromHistory = false,
  }) async {
    final session = _sessionKey();
    final opened = await navigation.handle(item, deduplicate: !fromHistory);
    if (opened && !item.isRead && session != null && _sessionKey() == session) {
      await ref.read(notificationsProvider.notifier).markRead(item.id);
    }
  }

  Future<NotificationDestination> _resolve(AppNotificationItem item) async {
    switch (item.type) {
      case 'product':
        final id = item.payload['product_id']?.toString() ?? '';
        if (int.tryParse(id) == null) {
          throw const FormatException('Invalid product target');
        }
        final product = await ref
            .read(productsRepositoryProvider)
            .getProductById(id);
        if (product == null) throw StateError('Product unavailable');
        return NotificationDestination(AppRoutes.product, arguments: product);
      case 'collection':
        final slug = item.payload['collection_slug']?.toString() ?? '';
        if (slug.isEmpty || slug.contains('/')) {
          throw const FormatException('Invalid collection target');
        }
        await ref.read(productsRepositoryProvider).getCollectionDetails(slug);
        return NotificationDestination(
          AppRoutes.collectionDetails,
          arguments: slug,
        );
      case 'order':
        final id = item.payload['order_id']?.toString() ?? '';
        if (int.tryParse(id) == null) {
          throw const FormatException('Invalid order target');
        }
        final order = await ref.read(ordersRepositoryProvider).getOrderById(id);
        if (order == null) throw StateError('Order unavailable');
        return NotificationDestination(
          AppRoutes.orderTracking,
          arguments: order,
        );
      default:
        return NotificationNavigationHandler.simpleDestination(item.type);
    }
  }

  Future<void> _open(
    AppNotificationItem item,
    NotificationDestination target,
  ) async {
    final navigator = appNavigatorKey.currentState;
    final session = _sessionKey();
    if (navigator == null) throw StateError('Navigator not ready');
    ref.read(mainNavigationProvider.notifier).changeTab(target.cart ? 3 : 0);
    // Navigator futures complete when routes are popped, so they must not be awaited here.
    if (target.route != null) {
      final hasMainRoot = navigator.widget.initialRoute == AppRoutes.main;
      if (hasMainRoot) {
        navigator.pushNamedAndRemoveUntil(
          target.route!,
          (route) => route.settings.name == AppRoutes.main,
          arguments: target.arguments,
        );
      } else {
        navigator.pushNamedAndRemoveUntil(AppRoutes.main, (_) => false);
        navigator.pushNamed(target.route!, arguments: target.arguments);
      }
    } else {
      navigator.pushNamedAndRemoveUntil(AppRoutes.main, (_) => false);
      if (!target.cart) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!_disposed && navigator.mounted && _sessionKey() == session) {
            showDialog<void>(
              context: navigator.context,
              builder: (_) => NotificationDetailsDialog(notification: item),
            );
          }
        });
      }
    }
  }

  Future<void> supervise(
    Future<void> Function() action, {
    bool visible = false,
  }) async {
    try {
      await action();
    } catch (error, stack) {
      if (error is DioException && CancelToken.isCancel(error)) return;
      if (visible && !_disposed && ref.mounted) {
        AppNotifier.error(
          'تعذّر فتح الإشعار. قد يكون المورد غير متاح؛ حاول مجددًا من سجل الإشعارات.',
          isKey: false,
        );
      }
      // Failed syncs retain their unconfirmed state for the next lifecycle sync.
      // Routine connectivity/session failures are not crash incidents.
      if (error is NetworkException || error is UnauthorizedException) {
        debugPrint('[FCM] Operation deferred (${error.runtimeType}).');
        return;
      }
      await _report(error, stack);
    }
  }

  Future<void> _report(Object error, StackTrace stack) async {
    try {
      // Keep the original stack and error type, but omit server messages,
      // response bodies and request URLs which may contain private data.
      await (crashlytics ?? FirebaseCrashlytics.instance).recordError(
        'Notification operation failed (${error.runtimeType})',
        stack,
        reason: 'Handled notification operation failure',
        information: [
          if (error is ApiException && error.statusCode != null)
            'http_status: ${error.statusCode}',
        ],
        fatal: false,
      );
    } catch (reportError) {
      // Reporting failure must not turn a handled request failure into a crash.
      debugPrint(
        '[FCM] Operation failed (${error.runtimeType}); '
        'non-fatal reporting unavailable (${reportError.runtimeType}).',
      );
    }
  }

  void _resetTokenRetry() {
    _tokenRetryTimer?.cancel();
    _tokenRetryCount = 0;
  }

  void _scheduleTokenRetry(String? session) {
    if (_disposed || _stopping || (_tokenRetryTimer?.isActive ?? false)) return;
    if (_tokenRetryCount >= 3) return;
    final delay = Duration(seconds: 4 << _tokenRetryCount);
    _tokenRetryCount++;
    _tokenRetryTimer = Timer(delay, () {
      if (_disposed || _stopping || _sessionKey() != session) return;
      supervise(() => synchronize());
    });
  }

  void dispose() {
    _disposed = true;
    _tokenRetryTimer?.cancel();
    InAppNotificationBanner.dismiss();
    if (_started) {
      _firebase.onForegroundNotification = null;
      _firebase.onNotificationOpened = null;
    }
  }
}

class NotificationLifecycle extends ConsumerStatefulWidget {
  const NotificationLifecycle({super.key, required this.child});
  final Widget child;
  @override
  ConsumerState<NotificationLifecycle> createState() =>
      _NotificationLifecycleState();
}

class _NotificationLifecycleState extends ConsumerState<NotificationLifecycle>
    with WidgetsBindingObserver {
  Timer? _cartDebounce;
  DateTime? _lastResumeRefresh;
  static const Duration _resumeRefreshCooldown = Duration(seconds: 30);
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ref.listenManual(
      authSessionProvider.select(
        (s) => (s.status, s.customerId, s.sessionGeneration, s.isBootstrapping),
      ),
      (_, next) => _scheduleSync(),
      fireImmediately: true,
    );
    ref.listenManual(
      cartProvider.select((s) => s.itemCount),
      (_, next) => _scheduleCartSync(),
    );
  }

  void _scheduleCartSync() {
    _cartDebounce?.cancel();
    _cartDebounce = Timer(const Duration(seconds: 2), () {
      if (!mounted) return;
      final service = ref.read(fcmNotificationServiceProvider);
      service.supervise(service.syncCartReminder);
    });
  }

  void _scheduleSync() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final service = ref.read(fcmNotificationServiceProvider);
      service.supervise(service.sessionChanged);
      _scheduleCartSync();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _scheduleSync();
      final isAuthenticated = ref
          .read(authSessionProvider)
          .isVerifiedAuthenticated;
      final now = DateTime.now();
      final shouldRefresh =
          isAuthenticated &&
          (_lastResumeRefresh == null ||
              now.difference(_lastResumeRefresh!) >= _resumeRefreshCooldown);
      if (shouldRefresh) {
        _lastResumeRefresh = now;
        ref.invalidate(notificationsProvider);
      }
    }
  }

  @override
  void dispose() {
    _cartDebounce?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

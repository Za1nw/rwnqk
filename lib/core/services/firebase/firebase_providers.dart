import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'firebase_analytics_service.dart';
import 'firebase_app_check_service.dart';
import 'firebase_messaging_service.dart';
import 'firebase_remote_config_service.dart';
import 'models/app_remote_config.dart';

export 'firebase_remote_config_service.dart';
export 'models/app_remote_config.dart';

/// حالة إذن الإشعارات كما يراها نظام التشغيل.
final notificationPermissionProvider = FutureProvider<bool>((ref) {
  return ref.watch(firebaseMessagingServiceProvider).areNotificationsEnabled();
});

/// مزود خدمة تحليلات Firebase
final firebaseAnalyticsServiceProvider = Provider<FirebaseAnalyticsService>((
  ref,
) {
  return FirebaseAnalyticsService.instance;
});

/// مزود خدمة الإشعارات FCM
final firebaseMessagingServiceProvider = Provider<FirebaseMessagingService>((
  ref,
) {
  return FirebaseMessagingService.instance;
});

/// مزود خدمة التحقق من سلامة التطبيق App Check
final firebaseAppCheckServiceProvider = Provider<FirebaseAppCheckService>((
  ref,
) {
  return FirebaseAppCheckService.instance;
});

/// مزود خدمة الإعدادات عن بُعد Firebase Remote Config
final firebaseRemoteConfigServiceProvider =
    Provider<FirebaseRemoteConfigService>((ref) {
      return FirebaseRemoteConfigService.instance;
    });

/// نوتيفاير تفاعلي يعكس أحدث لقطة من [AppRemoteConfig] ويتحدث تلقائياً مع البث الحي.
class RemoteConfigNotifier extends Notifier<AppRemoteConfig> {
  @override
  AppRemoteConfig build() {
    final service = ref.watch(firebaseRemoteConfigServiceProvider);
    final sub = service.configStream.listen((updated) {
      state = updated;
    });
    ref.onDispose(sub.cancel);
    return service.current;
  }

  /// فرض فحص فوري لأحدث إعدادات من خوادم Firebase (مثلاً من شاشة الصيانة).
  Future<bool> forceRefresh() async {
    final service = ref.read(firebaseRemoteConfigServiceProvider);
    final ok = await service.forceRefresh();
    state = service.current;
    return ok;
  }
}

/// المزود التفاعلي الموحد لإعدادات Remote Config عبر كافة شاشات التطبيق.
final remoteConfigProvider =
    NotifierProvider<RemoteConfigNotifier, AppRemoteConfig>(
      RemoteConfigNotifier.new,
    );

/// مزود حالة تحديث التطبيق (محدّث / تحديث اختياري / تحديث إجباري).
final appUpdateStatusProvider = Provider<AppUpdateStatus>((ref) {
  final config = ref.watch(remoteConfigProvider);
  final service = ref.watch(firebaseRemoteConfigServiceProvider);
  return config.evaluateUpdateStatus(
    currentVersion: service.appVersion,
    rawBuildNumber: service.rawBuildNumber,
  );
});

/// مزود نص إصدار التطبيق الفعلي المقروء من الحزمة (مثل `1.0.0`).
final appVersionStringProvider = Provider<String>((ref) {
  ref.watch(remoteConfigProvider);
  return ref.watch(firebaseRemoteConfigServiceProvider).appVersion;
});

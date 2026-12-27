import 'dart:async';

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:rwnaqk_frontend/core/constants/local_storage_keys.dart';
import 'package:rwnaqk_frontend/core/services/firebase/models/app_remote_config.dart';
import 'package:rwnaqk_frontend/modules/home/data/home_local_cache.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// الخدمة المركزية لإدارة الإعدادات عن بُعد عبر Firebase Remote Config.
///
/// مصممة وفق معايير الإنتاج:
/// - قيم افتراضية محلية آمنة (Fail-Open للإعدادات التشغيلية عند انقطاع الإنترنت).
/// - مهلة جلب محدودة صارمة عند الإقلاع (2.5 ثانية) لعدم تأخير `AppStartup`.
/// - استماع لحظي للتحديثات الحية (`onConfigUpdated`) لتفعيل الصيانة أو التحديث الإجباري فوراً.
/// - إبطال تلقائي للكاش المحلي عند رفع `remote_cache_epoch`.
class FirebaseRemoteConfigService {
  FirebaseRemoteConfigService([this._remoteConfig]);

  static FirebaseRemoteConfigService? _instance;

  static FirebaseRemoteConfigService get instance =>
      _instance ??= FirebaseRemoteConfigService();

  @visibleForTesting
  static set instance(FirebaseRemoteConfigService value) => _instance = value;

  final FirebaseRemoteConfig? _remoteConfig;
  FirebaseRemoteConfig get _rc =>
      _remoteConfig ?? FirebaseRemoteConfig.instance;

  final StreamController<AppRemoteConfig> _configController =
      StreamController<AppRemoteConfig>.broadcast();
  StreamSubscription<RemoteConfigUpdate>? _realtimeSubscription;
  final List<VoidCallback> _cacheBustListeners = <VoidCallback>[];

  AppRemoteConfig _current = const AppRemoteConfig();
  String _appVersion = '1.0.0';
  int _rawBuildNumber = 93;
  bool _isInitialized = false;

  /// اللقطة الحالية الفعّالة لجميع إعدادات Remote Config.
  AppRemoteConfig get current => _current;

  /// بث التحديثات الحية عند تغير أي إعداد من لوحة تحكم Firebase.
  Stream<AppRemoteConfig> get configStream => _configController.stream;

  bool get isInitialized => _isInitialized;
  String get appVersion => _appVersion;
  int get rawBuildNumber => _rawBuildNumber;

  int get normalizedBuildNumber {
    final maxRef = _current.minRequiredBuild > _current.latestRecommendedBuild
        ? _current.minRequiredBuild
        : _current.latestRecommendedBuild;
    return AppRemoteConfig.normalizeBuildNumber(
      _rawBuildNumber,
      referenceBuild: maxRef,
    );
  }

  /// حالة التحديث المحسوبة للإصدار الحالي.
  AppUpdateStatus get updateStatus => _current.evaluateUpdateStatus(
    currentVersion: _appVersion,
    rawBuildNumber: _rawBuildNumber,
  );

  /// تسجيل مستمع لمسح الكاش بالذاكرة (مثل `CatalogCacheStore`) عند تغير `remote_cache_epoch`.
  void addCacheBustListener(VoidCallback listener) {
    if (!_cacheBustListeners.contains(listener)) {
      _cacheBustListeners.add(listener);
    }
  }

  void removeCacheBustListener(VoidCallback listener) {
    _cacheBustListeners.remove(listener);
  }

  /// تهيئة الخدمة وجلب أحدث القيم بمهلة زمنية محدودة لا تعطل الإقلاع.
  Future<AppRemoteConfig> initialize({
    SharedPreferences? prefs,
    Duration startupFetchTimeout = const Duration(milliseconds: 2500),
  }) async {
    await _loadPackageInfo();
    final defaults = AppRemoteConfig.defaultsFromEnv();
    if (!_isInitialized) {
      _current = defaults;
    }

    if (Firebase.apps.isEmpty) {
      return _current;
    }

    try {
      final rc = _rc;
      await rc.setConfigSettings(
        RemoteConfigSettings(
          fetchTimeout: const Duration(seconds: 4),
          minimumFetchInterval: kDebugMode
              ? const Duration(minutes: 1)
              : const Duration(minutes: 15),
        ),
      );
      await rc.setDefaults(defaults.toDefaultsMap());

      // تفعيل أي قيم مخزنة مسبقاً فوراً قبل الجلب الشبكي
      try {
        await rc.activate();
        _rebuildSnapshot(defaults);
      } catch (e) {
        debugPrint('[RemoteConfig] Cached activate warning: $e');
      }

      // جلب وتفعيل القيم الحديثة ضمن نافذة زمنية قصيرة لحماية زمن الإقلاع
      try {
        await rc.fetchAndActivate().timeout(startupFetchTimeout);
        _rebuildSnapshot(defaults);
      } catch (e) {
        debugPrint(
          '[RemoteConfig] Startup fetch timed out or offline (using active/default values): $e',
        );
      }

      _isInitialized = true;
      await _applySideEffects(prefs);
      _startRealtimeListener(defaults, prefs);
      _emit(_current);
    } catch (e, st) {
      debugPrint('[RemoteConfig] Initialization warning: $e\n$st');
    }

    return _current;
  }

  /// تحديث فوري بطلب المستخدم (مثل زر "تحقق مرة أخرى" في شاشة الصيانة) يتجاوز مهلة الكاش.
  Future<bool> forceRefresh({SharedPreferences? prefs}) async {
    if (Firebase.apps.isEmpty) return false;
    final defaults = AppRemoteConfig.defaultsFromEnv();
    try {
      final rc = _rc;
      await rc.setConfigSettings(
        RemoteConfigSettings(
          fetchTimeout: const Duration(seconds: 6),
          minimumFetchInterval: Duration.zero,
        ),
      );
      await rc.fetchAndActivate().timeout(const Duration(seconds: 6));
      _rebuildSnapshot(defaults);
      await _applySideEffects(prefs);
      _emit(_current);

      // استعادة الفاصل الزمني المعتاد بعد الفحص اليدوي لحماية الحصة (Quota)
      unawaited(
        rc.setConfigSettings(
          RemoteConfigSettings(
            fetchTimeout: const Duration(seconds: 4),
            minimumFetchInterval: kDebugMode
                ? const Duration(minutes: 1)
                : const Duration(minutes: 15),
          ),
        ),
      );
      return true;
    } catch (e) {
      debugPrint('[RemoteConfig] Force refresh warning: $e');
      return false;
    }
  }

  Future<void> _loadPackageInfo() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (info.version.trim().isNotEmpty) {
        _appVersion = info.version.trim();
      }
      final parsedBuild = int.tryParse(info.buildNumber.trim());
      if (parsedBuild != null && parsedBuild > 0) {
        _rawBuildNumber = parsedBuild;
      }
    } catch (_) {
      // الاحتفاظ بالقيم الاحتياطية في بيئات الاختبار
    }
  }

  void _rebuildSnapshot(AppRemoteConfig defaults) {
    final rc = _rc;
    _current = AppRemoteConfig.fromReaders(
      baseDefaults: defaults,
      readBool: (key, fallback) {
        try {
          return rc.getBool(key);
        } catch (_) {
          return fallback;
        }
      },
      readInt: (key, fallback) {
        try {
          return rc.getInt(key);
        } catch (_) {
          return fallback;
        }
      },
      readString: (key, fallback) {
        try {
          return rc.getString(key);
        } catch (_) {
          return fallback;
        }
      },
    );
  }

  void _startRealtimeListener(
    AppRemoteConfig defaults,
    SharedPreferences? initialPrefs,
  ) {
    if (kIsWeb || _realtimeSubscription != null) return;
    try {
      _realtimeSubscription = _rc.onConfigUpdated.listen(
        (RemoteConfigUpdate event) async {
          try {
            await _rc.activate();
            _rebuildSnapshot(defaults);
            // بث التغيير فوراً قبل المهام الجانبية (SharedPreferences / Analytics)
            // لضمان الانتقال اللحظي لشاشة الصيانة أو التحديث الإجباري.
            _emit(_current);
            await _applySideEffects(initialPrefs);
            debugPrint(
              '[RemoteConfig] Live update applied for keys: ${event.updatedKeys.join(", ")}',
            );
          } catch (e) {
            debugPrint('[RemoteConfig] Live activate warning: $e');
          }
        },
        onError: (Object error) {
          debugPrint('[RemoteConfig] Live listener warning: $error');
        },
      );
    } catch (e) {
      debugPrint('[RemoteConfig] Realtime listener unavailable: $e');
    }
  }

  Future<void> _applySideEffects([SharedPreferences? providedPrefs]) async {
    SharedPreferences? prefs = providedPrefs;
    if (prefs == null) {
      try {
        prefs = await SharedPreferences.getInstance();
      } catch (_) {}
    }

    if (prefs != null) {
      // 1. حفظ خيار HTTP/2 المخصص ليُقرأ مبكراً قبل فتح المقبس في الإقلاع القادم
      await prefs.setBool(
        LocalStorageKeys.remoteCustomHttp2Enabled,
        _current.networkCustomHttp2Enabled,
      );

      // 2. فحص جيل الكاش (Remote Cache Busting)
      final savedEpoch = prefs.getInt(LocalStorageKeys.remoteCacheEpoch);
      if (savedEpoch != null && _current.remoteCacheEpoch > savedEpoch) {
        debugPrint(
          '[RemoteConfig] Cache epoch advanced ($savedEpoch -> ${_current.remoteCacheEpoch}). Clearing local caches.',
        );
        await HomeLocalCache(prefs).clear();
        for (final listener in List<VoidCallback>.from(_cacheBustListeners)) {
          try {
            listener();
          } catch (_) {}
        }
      }
      if (savedEpoch != _current.remoteCacheEpoch) {
        await prefs.setInt(
          LocalStorageKeys.remoteCacheEpoch,
          _current.remoteCacheEpoch,
        );
      }
    }

    // 3. تحديث حالة جمع Crashlytics و Analytics حسب السياسة عن بُعد
    if (Firebase.apps.isNotEmpty) {
      try {
        await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(
          !kDebugMode && _current.crashlyticsEnabled,
        );
      } catch (_) {}
      try {
        await FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(
          _current.analyticsEnabled,
        );
      } catch (_) {}
    }
  }

  void _emit(AppRemoteConfig snapshot) {
    if (!_configController.isClosed) {
      _configController.add(snapshot);
    }
  }

  /// فرض بوابة التحديث الإجباري فور استلام استجابة `426 Upgrade Required` من خادم Laravel.
  void enforceServerUpgradeGate({
    int? minBuild,
    String? message,
    String? storeUrl,
  }) {
    final targetMinBuild =
        (minBuild != null && minBuild > _current.minRequiredBuild)
        ? minBuild
        : (normalizedBuildNumber + 1);
    final map = _current.toDefaultsMap();
    map[RemoteConfigKeys.minRequiredBuild] = targetMinBuild;
    if (message != null && message.trim().isNotEmpty) {
      map[RemoteConfigKeys.updateBodyAr] = message.trim();
    }
    if (storeUrl != null && storeUrl.trim().isNotEmpty) {
      if (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS) {
        map[RemoteConfigKeys.storeUrlIos] = storeUrl.trim();
      } else {
        map[RemoteConfigKeys.storeUrlAndroid] = storeUrl.trim();
      }
    }
    _current = AppRemoteConfig.fromMap(map, baseDefaults: _current);
    _emit(_current);
  }

  /// فرض بوابة الصيانة فور استلام استجابة `503 MAINTENANCE_MODE` مهيكلة من خادم Laravel.
  void enforceServerMaintenanceGate({String? message, String? expectedEndIso}) {
    if (_current.maintenanceModeEnabled) return;
    final map = _current.toDefaultsMap();
    map[RemoteConfigKeys.maintenanceModeEnabled] = true;
    if (message != null && message.trim().isNotEmpty) {
      map[RemoteConfigKeys.maintenanceMessageAr] = message.trim();
    }
    if (expectedEndIso != null && expectedEndIso.trim().isNotEmpty) {
      map[RemoteConfigKeys.maintenanceEtaIso] = expectedEndIso.trim();
    }
    _current = AppRemoteConfig.fromMap(map, baseDefaults: _current);
    _emit(_current);
  }

  /// أداة مخصصة للاختبارات لحقن لقطة إعدادات وإصدار محدد دون الاتصال بـ Firebase.
  @visibleForTesting
  void setSnapshotForTesting(
    AppRemoteConfig snapshot, {
    String? appVersion,
    int? rawBuildNumber,
  }) {
    _current = snapshot;
    if (appVersion != null) _appVersion = appVersion;
    if (rawBuildNumber != null) _rawBuildNumber = rawBuildNumber;
    _isInitialized = true;
    _emit(_current);
  }

  @visibleForTesting
  void resetForTesting() {
    _current = const AppRemoteConfig();
    _appVersion = '1.0.0';
    _rawBuildNumber = 93;
    _isInitialized = false;
    _emit(_current);
  }

  void dispose() {
    _realtimeSubscription?.cancel();
    _realtimeSubscription = null;
    _cacheBustListeners.clear();
  }
}

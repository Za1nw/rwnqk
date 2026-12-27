import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:rwnaqk_frontend/core/constants/app_env.dart';
import 'package:rwnaqk_frontend/firebase_options.dart';

import 'app_check_diagnostics_service.dart';
import 'firebase_analytics_service.dart';
import 'firebase_app_check_service.dart';
import 'firebase_messaging_service.dart';
import 'firebase_remote_config_service.dart';

/// المنسق الرئيسي لتهيئة خدمات Firebase المعتمدة في التطبيق:
/// 1. Firebase Core (تهيئة عامة بمشروع rwnaqk-516119)
/// 2. Firebase App Check (حماية التطبيق والتحقق من سلامة البيئة)
/// 3. Firebase Analytics (تحليلات متوافقة مع الخصوصية دون PII)
/// 4. Firebase Cloud Messaging (FCM) (إشعارات السيرفر المخصص)
///
/// ملاحظة هامة: لا يتضمن Firestore أو Firebase Auth أو Firebase Hosting
/// حيث يعتمد التطبيق كلياً على سيرفر الباك إند المخصص (Laravel API).
class AppFirebaseService {
  const AppFirebaseService._();

  static bool _isInitialized = false;

  static bool get isInitialized => _isInitialized;

  /// تهيئة خدمات Firebase الأساسية وحماية App Check قبل السماح بالطلبات الشبكية
  static Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      // 1. تهيئة Firebase Core بسرعة مع تجاوز حالة وجود التطبيق مسبقاً (مثل Hot Restart)
      if (Firebase.apps.isEmpty) {
        try {
          await Firebase.initializeApp(
            options: DefaultFirebaseOptions.currentPlatform,
          ).timeout(const Duration(seconds: 4));
        } on FirebaseException catch (e) {
          if (e.code != 'duplicate-app') rethrow;
        }
      }

      // 2. تهيئة Firebase Remote Config بمهلة إقلاع قصيرة لقراءة بوابات الصيانة والتحديث ومفاتيح الطوارئ
      await FirebaseRemoteConfigService.instance.initialize();
      final remoteConfig = FirebaseRemoteConfigService.instance.current;

      // تفعيل Crashlytics في غير وضع التطوير وفق إعداد التحكم عن بُعد
      try {
        await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(
          !kDebugMode && remoteConfig.crashlyticsEnabled,
        );
      } catch (e) {
        debugPrint('[AppFirebaseService] Crashlytics init warning: $e');
      }

      // 3. تفعيل Firebase App Check عند تفعيله محلياً وعدم تعطيله بمفتاح الطوارئ عن بُعد
      if (AppEnv.enableAppCheck && remoteConfig.appCheckClientEnabled) {
        await FirebaseAppCheckService.instance.initialize().timeout(
          const Duration(seconds: 10),
        );
      }

      _isInitialized = true;
      debugPrint('[AppFirebaseService] Firebase Core initialized.');

      // 3. تشغيل باقي الخدمات غير الأمنية (Analytics, FCM) بشكل غير متزامن في الخلفية
      unawaited(_initializeBackgroundServices());
    } catch (e, stack) {
      unawaited(
        AppCheckDiagnosticsService.instance.recordFailure(
          stage: AppCheckDiagnosticStage.firebaseInitialization,
          error: e,
          stackTrace: stack,
          isLocal: true,
        ),
      );
      debugPrint(
        '[AppFirebaseService] Firebase initialization warning: $e\n$stack',
      );
    }
  }

  /// تهيئة الخدمات الفرعية غير الأمنية في الخلفية (Analytics, FCM) دون تعطيل الإقلاع
  static Future<void> _initializeBackgroundServices() async {
    // تهيئة Analytics
    try {
      await FirebaseAnalyticsService.instance
          .logScreenView(screenName: 'app_launch')
          .timeout(const Duration(seconds: 4));
    } catch (e) {
      debugPrint('[AppFirebaseService] Analytics init warning: $e');
    }

    // تهيئة FCM
    try {
      await FirebaseMessagingService.instance.initialize().timeout(
        const Duration(seconds: 8),
      );
    } catch (e) {
      debugPrint('[AppFirebaseService] FCM init warning: $e');
    }

    debugPrint('[AppFirebaseService] Background Firebase services processed.');
  }
}

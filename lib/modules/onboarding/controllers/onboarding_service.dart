import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/constants/local_storage_keys.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// نموذج شريحة العرض التقديمي في شاشة التهيئة [OnboardingScreen].
/// تحمل صورة منفصلة للوضع النهاري وواحدة للوضع الليلي لضمان التباين المثالي.
class OnboardingSlide {
  final IconData icon;
  final String lightImageAsset;
  final String darkImageAsset;
  final String titleKey;
  final String subtitleKey;

  const OnboardingSlide({
    required this.icon,
    required this.lightImageAsset,
    required this.darkImageAsset,
    required this.titleKey,
    required this.subtitleKey,
  });

  /// يعرض الصورة المناسبة لـ [isDark] الحالية.
  String imageAssetFor({required bool isDark}) =>
      isDark ? darkImageAsset : lightImageAsset;
}

/// خدمة بيانات ومنطق شاشة التهيئة والتحقق من حفظ حالة الإتمام.
class OnboardingService {
  OnboardingService({SharedPreferences? preferences}) : _prefs = preferences;

  final SharedPreferences? _prefs;

  Future<SharedPreferences> _getPrefs() async {
    return _prefs ?? await SharedPreferences.getInstance();
  }

  /// التحقق هل أكمل العميل شاشة التهيئة مسبقاً (قراءة متزامنة عند توفر كائن التفضيلات).
  bool hasSeenOnboardingSync() {
    try {
      return _prefs?.getBool(LocalStorageKeys.onboardingSeen) ?? false;
    } catch (_) {
      return false;
    }
  }

  /// التحقق هل أكمل العميل شاشة التهيئة مسبقاً.
  Future<bool> hasSeenOnboarding() async {
    try {
      final prefs = await _getPrefs();
      return prefs.getBool(LocalStorageKeys.onboardingSeen) ?? false;
    } catch (_) {
      return false;
    }
  }

  /// تسجيل إتمام شاشة التهيئة وحفظها في التخزين المحلي الدائم.
  Future<bool> markOnboardingAsSeen() async {
    try {
      final prefs = await _getPrefs();
      return await prefs.setBool(LocalStorageKeys.onboardingSeen, true);
    } catch (_) {
      return false;
    }
  }

  /// الشرائح المعروضة في شاشة التهيئة.
  List<OnboardingSlide> get slides => const <OnboardingSlide>[
        OnboardingSlide(
          icon: Icons.shopping_bag_rounded,
          lightImageAsset: 'assets/onboarding/light/slide_1.png',
          darkImageAsset: 'assets/onboarding/dark/slide_1.png',
          titleKey: 'onboarding.s1_title',
          subtitleKey: 'onboarding.s1_subtitle',
        ),
        OnboardingSlide(
          icon: Icons.payment_rounded,
          lightImageAsset: 'assets/onboarding/light/slide_2.png',
          darkImageAsset: 'assets/onboarding/dark/slide_2.png',
          titleKey: 'onboarding.s2_title',
          subtitleKey: 'onboarding.s2_subtitle',
        ),
        OnboardingSlide(
          icon: Icons.local_shipping_rounded,
          lightImageAsset: 'assets/onboarding/light/slide_3.png',
          darkImageAsset: 'assets/onboarding/dark/slide_3.png',
          titleKey: 'onboarding.s3_title',
          subtitleKey: 'onboarding.s3_subtitle',
        ),
      ];

  /// التحقق هل الفهرس الحالي يمثل الشريحة الأخيرة.
  bool isLastPage({
    required int currentIndex,
    required int totalSlides,
  }) {
    if (totalSlides <= 0) return true;
    return currentIndex == totalSlides - 1;
  }
}

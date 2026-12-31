import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:rwnaqk_frontend/core/constants/app_env.dart';

/// مفاتيح Firebase Remote Config الموحدة في التطبيق لمنع الأخطاء النصية.
abstract final class RemoteConfigKeys {
  // P0: Maintenance Mode
  static const String maintenanceModeEnabled = 'maintenance_mode_enabled';
  static const String maintenanceCheckoutOnlyDisabled =
      'maintenance_checkout_only_disabled';
  static const String maintenanceTitleAr = 'maintenance_title_ar';
  static const String maintenanceMessageAr = 'maintenance_message_ar';
  static const String maintenanceEtaIso = 'maintenance_eta_iso';
  static const String maintenanceWhatsappEnabled =
      'maintenance_whatsapp_enabled';

  // P0: App Version & Update Management
  static const String minRequiredVersion = 'min_required_version';
  static const String minRequiredBuild = 'min_required_build';
  static const String latestRecommendedVersion = 'latest_recommended_version';
  static const String latestRecommendedBuild = 'latest_recommended_build';
  static const String blockedBuildsCsv = 'blocked_builds_csv';
  static const String softUpdateCooldownHours = 'soft_update_cooldown_hours';
  static const String storeUrlAndroid = 'store_url_android';
  static const String storeUrlIos = 'store_url_ios';
  static const String updateTitleAr = 'update_title_ar';
  static const String updateBodyAr = 'update_body_ar';

  // P0: Emergency Kill-Switches & Anti-Abuse
  static const String appCheckClientEnabled = 'app_check_client_enabled';
  static const String appCheckDiagnosticsUploadEnabled =
      'app_check_diagnostics_upload_enabled';
  static const String appCheckRateLimitCooldownSec =
      'app_check_rate_limit_cooldown_sec';
  static const String networkCustomHttp2Enabled =
      'network_custom_http2_enabled';
  static const String networkHttp3Enabled = 'network_http3_enabled';
  static const String featureRegistrationEnabled =
      'feature_registration_enabled';
  static const String otpResendCooldownSeconds = 'otp_resend_cooldown_seconds';

  // P1: Support, Legal & Dynamic Content
  static const String supportWhatsapp = 'support_whatsapp';
  static const String supportPhone = 'support_phone';
  static const String supportEmail = 'support_email';
  static const String supportWhatsappPrefillAr = 'support_whatsapp_prefill_ar';
  static const String termsUrl = 'terms_url';
  static const String privacyPolicyUrl = 'privacy_policy_url';
  static const String accountDeletionWebUrl = 'account_deletion_web_url';
  static const String socialLinksJson = 'social_links_json';
  static const String featureHelpCenterEnabled = 'feature_help_center_enabled';
  static const String helpCenterTitleAr = 'help_center_title_ar';
  static const String helpCenterSubtitleAr = 'help_center_subtitle_ar';
  static const String helpFaqItemsJson = 'help_faq_items_json';
  static const String operationalBannerJson = 'operational_banner_json';

  // P1: Phone Validation
  static const String authPhoneRegex = 'auth_phone_regex';
  static const String authPhoneValidationMsgAr = 'auth_phone_validation_msg_ar';

  // P1: Feature Flags & Home Experience
  static const String featureLanguageSwitcherEnabled =
      'feature_language_switcher_enabled';
  static const String featureGuestModeEnabled = 'feature_guest_mode_enabled';
  static const String featureOnboardingEnabled = 'feature_onboarding_enabled';
  static const String featureCartCouponEnabled = 'feature_cart_coupon_enabled';
  static const String featureFreeShippingMeterEnabled =
      'feature_free_shipping_meter_enabled';
  static const String featureProductReviewsEnabled =
      'feature_product_reviews_enabled';
  static const String featureListingInlineAdsEnabled =
      'feature_listing_inline_ads_enabled';
  static const String feature2faEnabled = 'feature_2fa_enabled';
  static const String featureBiometricAuthEnabled =
      'feature_biometric_auth_enabled';
  static const String featureReorderEnabled = 'feature_reorder_enabled';
  static const String homeSectionsVisibilityJson =
      'home_sections_visibility_json';
  static const String bannerAutoplayEnabled = 'banner_autoplay_enabled';
  static const String bannerAutoplayIntervalMs = 'banner_autoplay_interval_ms';

  // P2: Google Places Cost Control & Maps
  static const String placesPaidSdkEnabled = 'places_paid_sdk_enabled';
  static const String placesMinQueryChars = 'places_min_query_chars';
  static const String placesCountriesCsv = 'places_countries_csv';
  static const String featureGoogleMapsPickerEnabled =
      'feature_google_maps_picker_enabled';
  static const String locationCityPresetsJson = 'location_city_presets_json';

  // P2: Cache, CDN, Networking & Receipt Upload
  static const String remoteCacheEpoch = 'remote_cache_epoch';
  static const String homeCacheMaxAgeHours = 'home_cache_max_age_hours';
  static const String mediaCdnBaseUrl = 'media_cdn_base_url';
  static const String apiTimeoutSeconds = 'api_timeout_seconds';
  static const String defaultPageSize = 'default_page_size';
  static const String slowRequestThresholdMs = 'slow_request_threshold_ms';
  static const String receiptUploadMaxDimension =
      'receipt_upload_max_dimension';
  static const String receiptUploadQuality = 'receipt_upload_quality';

  // P2: Search, Telemetry & Notifications
  static const String searchTrendingTermsJson = 'search_trending_terms_json';
  static const String searchRemoteSuggestionsEnabled =
      'search_remote_suggestions_enabled';
  static const String searchMinQueryLength = 'search_min_query_length';
  static const String searchSuggestionsLimit = 'search_suggestions_limit';
  static const String analyticsEnabled = 'analytics_enabled';
  static const String analyticsCurrencyCode = 'analytics_currency_code';
  static const String crashlyticsEnabled = 'crashlytics_enabled';
  static const String fcmAutoPromptOnStartup = 'fcm_auto_prompt_on_startup';
  static const String fcmPublicTopicsJson = 'fcm_public_topics_json';
  static const String fcmCartReminderEnabled = 'fcm_cart_reminder_enabled';
  static const String postOrderReviewPromptEnabled =
      'post_order_review_prompt_enabled';
  static const String productDiscoveryEnabled = 'product_discovery_enabled';
  static const String productDiscoveryTelemetryEnabled =
      'product_discovery_telemetry_enabled';
}

/// حالة توافق إصدار التطبيق الحالي مقارنة بقيم Remote Config.
enum AppUpdateStatus { upToDate, softUpdateAvailable, forceUpdateRequired }

/// إعدادات شريط التنبيه التشغيلي داخل المتجر.
@immutable
class OperationalBannerConfig {
  const OperationalBannerConfig({
    this.enabled = false,
    this.id = '',
    this.placement = 'home',
    this.severity = 'info',
    this.textAr = '',
    this.dismissible = true,
  });

  final bool enabled;
  final String id;

  /// مواضع العرض المدعومة: `home`, `cart`, `checkout`, `all`
  final String placement;

  /// درجة الأهمية: `info`, `warning`, `promo`
  final String severity;
  final String textAr;
  final bool dismissible;

  bool shouldShowOn(String screenPlacement) {
    if (!enabled || textAr.trim().isEmpty) return false;
    final norm = placement.trim().toLowerCase();
    return norm == 'all' || norm == screenPlacement.trim().toLowerCase();
  }

  factory OperationalBannerConfig.fromJsonString(String raw) {
    if (raw.trim().isEmpty) return const OperationalBannerConfig();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const OperationalBannerConfig();
      return OperationalBannerConfig(
        enabled: decoded['enabled'] == true,
        id: (decoded['id'] ?? '').toString().trim(),
        placement: (decoded['placement'] ?? 'home').toString().trim(),
        severity: (decoded['severity'] ?? 'info').toString().trim(),
        textAr: (decoded['text_ar'] ?? '').toString().trim(),
        dismissible: decoded['dismissible'] != false,
      );
    } catch (_) {
      return const OperationalBannerConfig();
    }
  }
}

/// التحكم بظهور أقسام الشاشة الرئيسية عن بُعد.
@immutable
class HomeSectionsVisibility {
  const HomeSectionsVisibility({
    this.banners = true,
    this.categories = true,
    this.collections = true,
    this.featuredOffers = true,
    this.discover = true,
  });

  final bool banners;
  final bool categories;
  final bool collections;
  final bool featuredOffers;
  final bool discover;

  factory HomeSectionsVisibility.fromJsonString(String raw) {
    if (raw.trim().isEmpty) return const HomeSectionsVisibility();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const HomeSectionsVisibility();
      return HomeSectionsVisibility(
        banners: decoded['banners'] != false,
        categories: decoded['categories'] != false,
        collections: decoded['collections'] != false,
        featuredOffers: decoded['featured_offers'] != false,
        discover: decoded['discover'] != false,
      );
    } catch (_) {
      return const HomeSectionsVisibility();
    }
  }
}

/// مدينة انتقال سريع على شاشة الخريطة.
@immutable
class RemoteCityPreset {
  const RemoteCityPreset({
    required this.name,
    required this.lat,
    required this.lng,
  });

  final String name;
  final double lat;
  final double lng;
}

/// عنصر سؤال شائع قادم من Remote Config.
@immutable
class RemoteFaqEntry {
  const RemoteFaqEntry({required this.question, required this.answer});

  final String question;
  final String answer;
}

/// اللقطة الموحدة غير القابلة للتعديل لجميع إعدادات Firebase Remote Config.
@immutable
class AppRemoteConfig {
  const AppRemoteConfig({
    this.maintenanceModeEnabled = false,
    this.maintenanceCheckoutOnlyDisabled = false,
    this.maintenanceTitleAr = 'نُجري تحسينات لخدمتكم بشكل أفضل',
    this.maintenanceMessageAr = 'متجر رَوْنَقُك في صيانة مجدولة قصيرة وسيعود خلال وقت وجيز. شكراً لتفهمكم.',
    this.maintenanceEtaIso = '',
    this.maintenanceWhatsappEnabled = true,
    this.minRequiredVersion = '1.0.0',
    this.minRequiredBuild = 1,
    this.latestRecommendedVersion = '1.0.0',
    this.latestRecommendedBuild = 1,
    this.blockedBuildsCsv = '',
    this.softUpdateCooldownHours = 48,
    this.storeUrlAndroid =
        'https://play.google.com/store/apps/details?id=com.rwnaqk.app',
    this.storeUrlIos = '',
    this.updateTitleAr = 'تحديث جديد متاح لتطبيق رَوْنَقُك',
    this.updateBodyAr = 'حدّث التطبيق الآن للاستمتاع بتجربة أسرع ومزايا جديدة.',
    this.appCheckClientEnabled = true,
    this.appCheckDiagnosticsUploadEnabled = true,
    this.appCheckRateLimitCooldownSec = 30,
    this.networkCustomHttp2Enabled = true,
    this.networkHttp3Enabled = true,
    this.featureRegistrationEnabled = true,
    this.otpResendCooldownSeconds = 60,
    this.supportWhatsapp = '+967771508902',
    this.supportPhone = '+967771508902',
    this.supportEmail = 'support@rwnaqk.com',
    this.supportWhatsappPrefillAr = 'مرحباً خدمة عملاء رَوْنَقُك، لدي استفسار.',
    this.termsUrl = 'https://rwnqk.com/terms',
    this.privacyPolicyUrl = 'https://rwnqk.com/privacy-policy',
    this.accountDeletionWebUrl = 'https://rwnqk.com/account-deletion',
    this.socialLinksJson = '',
    this.featureHelpCenterEnabled = true,
    this.helpCenterTitleAr = 'إجابات واضحة لأسئلتك',
    this.helpCenterSubtitleAr =
        'تصفح الأسئلة الشائعة واختر السؤال لمعرفة التفاصيل.',
    this.helpFaqItemsJson = '[]',
    this.operationalBannerJson = '',
    this.authPhoneRegex = r'^(?:(?:\+|00)?967|0)?(7[01378]\d{7})$',
    this.authPhoneValidationMsgAr =
        'يرجى إدخال رقم هاتف يمني صالح (يبدأ بـ 77، 78، 73، 71، أو 70)',
    this.featureLanguageSwitcherEnabled = false,
    this.featureGuestModeEnabled = true,
    this.featureOnboardingEnabled = true,
    this.featureCartCouponEnabled = true,
    this.featureFreeShippingMeterEnabled = true,
    this.featureProductReviewsEnabled = true,
    this.featureListingInlineAdsEnabled = true,
    this.feature2faEnabled = true,
    this.featureBiometricAuthEnabled = true,
    this.featureReorderEnabled = true,
    this.homeSectionsVisibilityJson = '',
    this.bannerAutoplayEnabled = true,
    this.bannerAutoplayIntervalMs = 4500,
    this.placesPaidSdkEnabled = true,
    this.placesMinQueryChars = 3,
    this.placesCountriesCsv = 'YE',
    this.featureGoogleMapsPickerEnabled = true,
    this.locationCityPresetsJson = '[]',
    this.remoteCacheEpoch = 1,
    this.homeCacheMaxAgeHours = 168,
    this.mediaCdnBaseUrl = '',
    this.apiTimeoutSeconds = 30,
    this.defaultPageSize = 15,
    this.slowRequestThresholdMs = 1500,
    this.receiptUploadMaxDimension = 1600,
    this.receiptUploadQuality = 75,
    this.searchTrendingTermsJson = '[]',
    this.searchRemoteSuggestionsEnabled = true,
    this.searchMinQueryLength = 2,
    this.searchSuggestionsLimit = 10,
    this.analyticsEnabled = true,
    this.analyticsCurrencyCode = 'YER',
    this.crashlyticsEnabled = true,
    this.fcmAutoPromptOnStartup = true,
    this.fcmPublicTopicsJson = '["all_customers","promotions"]',
    this.fcmCartReminderEnabled = true,
    this.postOrderReviewPromptEnabled = false,
    this.productDiscoveryEnabled = false,
    this.productDiscoveryTelemetryEnabled = false,
  });

  /// إنشاء الإعدادات الافتراضية المتوافقة مع بيئة `.env` الحالية عند الإقلاع.
  factory AppRemoteConfig.defaultsFromEnv() {
    final defaultSocialMap = <String, String>{
      'instagram': AppEnv.socialInstagramUrl,
      'facebook': AppEnv.socialFacebookUrl,
      'tiktok': AppEnv.socialTikTokUrl,
      'youtube': AppEnv.socialYouTubeUrl,
      'threads': AppEnv.socialThreadsUrl,
      'x': AppEnv.socialXUrl,
      'snapchat': AppEnv.socialSnapchatUrl,
    };

    return AppRemoteConfig(
      appCheckClientEnabled: AppEnv.enableAppCheck,
      supportWhatsapp: AppEnv.supportWhatsapp,
      supportPhone: AppEnv.supportPhone,
      supportEmail: AppEnv.supportEmail,
      termsUrl: AppEnv.termsUrl,
      privacyPolicyUrl: AppEnv.privacyPolicyUrl,
      accountDeletionWebUrl: '${AppEnv.webBaseUrl}/account-deletion',
      socialLinksJson: jsonEncode(defaultSocialMap),
      apiTimeoutSeconds: AppEnv.apiTimeoutSeconds,
      defaultPageSize: AppEnv.defaultPageSize,
    );
  }

  /// بناء اللقطة من دوال قراءة آمنة (تُستخدم مع FirebaseRemoteConfig أو مع خرائط الاختبار).
  factory AppRemoteConfig.fromReaders({
    required bool Function(String key, bool fallback) readBool,
    required int Function(String key, int fallback) readInt,
    required String Function(String key, String fallback) readString,
    AppRemoteConfig? baseDefaults,
  }) {
    final d = baseDefaults ?? AppRemoteConfig.defaultsFromEnv();

    int boundedInt(String key, int fallback, {required int min, int? max}) {
      final raw = readInt(key, fallback);
      if (raw < min) return min;
      if (max != null && raw > max) return max;
      return raw;
    }

    String nonEmptyStr(String key, String fallback) {
      final val = readString(key, fallback).trim();
      return val.isEmpty ? fallback : val;
    }

    return AppRemoteConfig(
      maintenanceModeEnabled: readBool(
        RemoteConfigKeys.maintenanceModeEnabled,
        d.maintenanceModeEnabled,
      ),
      maintenanceCheckoutOnlyDisabled: readBool(
        RemoteConfigKeys.maintenanceCheckoutOnlyDisabled,
        d.maintenanceCheckoutOnlyDisabled,
      ),
      maintenanceTitleAr: nonEmptyStr(
        RemoteConfigKeys.maintenanceTitleAr,
        d.maintenanceTitleAr,
      ),
      maintenanceMessageAr: nonEmptyStr(
        RemoteConfigKeys.maintenanceMessageAr,
        d.maintenanceMessageAr,
      ),
      maintenanceEtaIso: readString(
        RemoteConfigKeys.maintenanceEtaIso,
        d.maintenanceEtaIso,
      ).trim(),
      maintenanceWhatsappEnabled: readBool(
        RemoteConfigKeys.maintenanceWhatsappEnabled,
        d.maintenanceWhatsappEnabled,
      ),
      minRequiredVersion: nonEmptyStr(
        RemoteConfigKeys.minRequiredVersion,
        d.minRequiredVersion,
      ),
      minRequiredBuild: boundedInt(
        RemoteConfigKeys.minRequiredBuild,
        d.minRequiredBuild,
        min: 1,
      ),
      latestRecommendedVersion: nonEmptyStr(
        RemoteConfigKeys.latestRecommendedVersion,
        d.latestRecommendedVersion,
      ),
      latestRecommendedBuild: boundedInt(
        RemoteConfigKeys.latestRecommendedBuild,
        d.latestRecommendedBuild,
        min: 1,
      ),
      blockedBuildsCsv: readString(
        RemoteConfigKeys.blockedBuildsCsv,
        d.blockedBuildsCsv,
      ).trim(),
      softUpdateCooldownHours: boundedInt(
        RemoteConfigKeys.softUpdateCooldownHours,
        d.softUpdateCooldownHours,
        min: 1,
        max: 720,
      ),
      storeUrlAndroid: readString(
        RemoteConfigKeys.storeUrlAndroid,
        d.storeUrlAndroid,
      ).trim(),
      storeUrlIos: readString(
        RemoteConfigKeys.storeUrlIos,
        d.storeUrlIos,
      ).trim(),
      updateTitleAr: nonEmptyStr(
        RemoteConfigKeys.updateTitleAr,
        d.updateTitleAr,
      ),
      updateBodyAr: nonEmptyStr(RemoteConfigKeys.updateBodyAr, d.updateBodyAr),
      appCheckClientEnabled: readBool(
        RemoteConfigKeys.appCheckClientEnabled,
        d.appCheckClientEnabled,
      ),
      appCheckDiagnosticsUploadEnabled: readBool(
        RemoteConfigKeys.appCheckDiagnosticsUploadEnabled,
        d.appCheckDiagnosticsUploadEnabled,
      ),
      appCheckRateLimitCooldownSec: boundedInt(
        RemoteConfigKeys.appCheckRateLimitCooldownSec,
        d.appCheckRateLimitCooldownSec,
        min: 5,
        max: 600,
      ),
      networkCustomHttp2Enabled: readBool(
        RemoteConfigKeys.networkCustomHttp2Enabled,
        d.networkCustomHttp2Enabled,
      ),
      networkHttp3Enabled: readBool(
        RemoteConfigKeys.networkHttp3Enabled,
        d.networkHttp3Enabled,
      ),
      featureRegistrationEnabled: readBool(
        RemoteConfigKeys.featureRegistrationEnabled,
        d.featureRegistrationEnabled,
      ),
      otpResendCooldownSeconds: boundedInt(
        RemoteConfigKeys.otpResendCooldownSeconds,
        d.otpResendCooldownSeconds,
        min: 15,
        max: 600,
      ),
      supportWhatsapp: nonEmptyStr(
        RemoteConfigKeys.supportWhatsapp,
        d.supportWhatsapp,
      ),
      supportPhone: nonEmptyStr(RemoteConfigKeys.supportPhone, d.supportPhone),
      supportEmail: nonEmptyStr(RemoteConfigKeys.supportEmail, d.supportEmail),
      supportWhatsappPrefillAr: nonEmptyStr(
        RemoteConfigKeys.supportWhatsappPrefillAr,
        d.supportWhatsappPrefillAr,
      ),
      termsUrl: nonEmptyStr(RemoteConfigKeys.termsUrl, d.termsUrl),
      privacyPolicyUrl: nonEmptyStr(
        RemoteConfigKeys.privacyPolicyUrl,
        d.privacyPolicyUrl,
      ),
      accountDeletionWebUrl: nonEmptyStr(
        RemoteConfigKeys.accountDeletionWebUrl,
        d.accountDeletionWebUrl,
      ),
      socialLinksJson: readString(
        RemoteConfigKeys.socialLinksJson,
        d.socialLinksJson,
      ).trim(),
      featureHelpCenterEnabled: readBool(
        RemoteConfigKeys.featureHelpCenterEnabled,
        d.featureHelpCenterEnabled,
      ),
      helpCenterTitleAr: nonEmptyStr(
        RemoteConfigKeys.helpCenterTitleAr,
        d.helpCenterTitleAr,
      ),
      helpCenterSubtitleAr: nonEmptyStr(
        RemoteConfigKeys.helpCenterSubtitleAr,
        d.helpCenterSubtitleAr,
      ),
      helpFaqItemsJson: readString(
        RemoteConfigKeys.helpFaqItemsJson,
        d.helpFaqItemsJson,
      ).trim(),
      operationalBannerJson: readString(
        RemoteConfigKeys.operationalBannerJson,
        d.operationalBannerJson,
      ).trim(),
      authPhoneRegex: nonEmptyStr(
        RemoteConfigKeys.authPhoneRegex,
        d.authPhoneRegex,
      ),
      authPhoneValidationMsgAr: nonEmptyStr(
        RemoteConfigKeys.authPhoneValidationMsgAr,
        d.authPhoneValidationMsgAr,
      ),
      featureLanguageSwitcherEnabled: readBool(
        RemoteConfigKeys.featureLanguageSwitcherEnabled,
        d.featureLanguageSwitcherEnabled,
      ),
      featureGuestModeEnabled: readBool(
        RemoteConfigKeys.featureGuestModeEnabled,
        d.featureGuestModeEnabled,
      ),
      featureOnboardingEnabled: readBool(
        RemoteConfigKeys.featureOnboardingEnabled,
        d.featureOnboardingEnabled,
      ),
      featureCartCouponEnabled: readBool(
        RemoteConfigKeys.featureCartCouponEnabled,
        d.featureCartCouponEnabled,
      ),
      featureFreeShippingMeterEnabled: readBool(
        RemoteConfigKeys.featureFreeShippingMeterEnabled,
        d.featureFreeShippingMeterEnabled,
      ),
      featureProductReviewsEnabled: readBool(
        RemoteConfigKeys.featureProductReviewsEnabled,
        d.featureProductReviewsEnabled,
      ),
      featureListingInlineAdsEnabled: readBool(
        RemoteConfigKeys.featureListingInlineAdsEnabled,
        d.featureListingInlineAdsEnabled,
      ),
      feature2faEnabled: readBool(
        RemoteConfigKeys.feature2faEnabled,
        d.feature2faEnabled,
      ),
      featureBiometricAuthEnabled: readBool(
        RemoteConfigKeys.featureBiometricAuthEnabled,
        d.featureBiometricAuthEnabled,
      ),
      featureReorderEnabled: readBool(
        RemoteConfigKeys.featureReorderEnabled,
        d.featureReorderEnabled,
      ),
      homeSectionsVisibilityJson: readString(
        RemoteConfigKeys.homeSectionsVisibilityJson,
        d.homeSectionsVisibilityJson,
      ).trim(),
      bannerAutoplayEnabled: readBool(
        RemoteConfigKeys.bannerAutoplayEnabled,
        d.bannerAutoplayEnabled,
      ),
      bannerAutoplayIntervalMs: boundedInt(
        RemoteConfigKeys.bannerAutoplayIntervalMs,
        d.bannerAutoplayIntervalMs,
        min: 1500,
        max: 20000,
      ),
      placesPaidSdkEnabled: readBool(
        RemoteConfigKeys.placesPaidSdkEnabled,
        d.placesPaidSdkEnabled,
      ),
      placesMinQueryChars: boundedInt(
        RemoteConfigKeys.placesMinQueryChars,
        d.placesMinQueryChars,
        min: 2,
        max: 10,
      ),
      placesCountriesCsv: nonEmptyStr(
        RemoteConfigKeys.placesCountriesCsv,
        d.placesCountriesCsv,
      ),
      featureGoogleMapsPickerEnabled: readBool(
        RemoteConfigKeys.featureGoogleMapsPickerEnabled,
        d.featureGoogleMapsPickerEnabled,
      ),
      locationCityPresetsJson: readString(
        RemoteConfigKeys.locationCityPresetsJson,
        d.locationCityPresetsJson,
      ).trim(),
      remoteCacheEpoch: boundedInt(
        RemoteConfigKeys.remoteCacheEpoch,
        d.remoteCacheEpoch,
        min: 1,
      ),
      homeCacheMaxAgeHours: boundedInt(
        RemoteConfigKeys.homeCacheMaxAgeHours,
        d.homeCacheMaxAgeHours,
        min: 1,
        max: 720,
      ),
      mediaCdnBaseUrl: readString(
        RemoteConfigKeys.mediaCdnBaseUrl,
        d.mediaCdnBaseUrl,
      ).trim(),
      apiTimeoutSeconds: boundedInt(
        RemoteConfigKeys.apiTimeoutSeconds,
        d.apiTimeoutSeconds,
        min: 5,
        max: 120,
      ),
      defaultPageSize: boundedInt(
        RemoteConfigKeys.defaultPageSize,
        d.defaultPageSize,
        min: 6,
        max: 60,
      ),
      slowRequestThresholdMs: boundedInt(
        RemoteConfigKeys.slowRequestThresholdMs,
        d.slowRequestThresholdMs,
        min: 300,
        max: 15000,
      ),
      receiptUploadMaxDimension: boundedInt(
        RemoteConfigKeys.receiptUploadMaxDimension,
        d.receiptUploadMaxDimension,
        min: 800,
        max: 4096,
      ),
      receiptUploadQuality: boundedInt(
        RemoteConfigKeys.receiptUploadQuality,
        d.receiptUploadQuality,
        min: 40,
        max: 95,
      ),
      searchTrendingTermsJson: readString(
        RemoteConfigKeys.searchTrendingTermsJson,
        d.searchTrendingTermsJson,
      ).trim(),
      searchRemoteSuggestionsEnabled: readBool(
        RemoteConfigKeys.searchRemoteSuggestionsEnabled,
        d.searchRemoteSuggestionsEnabled,
      ),
      searchMinQueryLength: boundedInt(
        RemoteConfigKeys.searchMinQueryLength,
        d.searchMinQueryLength,
        min: 1,
        max: 10,
      ),
      searchSuggestionsLimit: boundedInt(
        RemoteConfigKeys.searchSuggestionsLimit,
        d.searchSuggestionsLimit,
        min: 3,
        max: 25,
      ),
      analyticsEnabled: readBool(
        RemoteConfigKeys.analyticsEnabled,
        d.analyticsEnabled,
      ),
      analyticsCurrencyCode: nonEmptyStr(
        RemoteConfigKeys.analyticsCurrencyCode,
        d.analyticsCurrencyCode,
      ).toUpperCase(),
      crashlyticsEnabled: readBool(
        RemoteConfigKeys.crashlyticsEnabled,
        d.crashlyticsEnabled,
      ),
      fcmAutoPromptOnStartup: readBool(
        RemoteConfigKeys.fcmAutoPromptOnStartup,
        d.fcmAutoPromptOnStartup,
      ),
      fcmPublicTopicsJson: readString(
        RemoteConfigKeys.fcmPublicTopicsJson,
        d.fcmPublicTopicsJson,
      ).trim(),
      fcmCartReminderEnabled: readBool(
        RemoteConfigKeys.fcmCartReminderEnabled,
        d.fcmCartReminderEnabled,
      ),
      postOrderReviewPromptEnabled: readBool(
        RemoteConfigKeys.postOrderReviewPromptEnabled,
        d.postOrderReviewPromptEnabled,
      ),
      productDiscoveryEnabled: readBool(
        RemoteConfigKeys.productDiscoveryEnabled,
        d.productDiscoveryEnabled,
      ),
      productDiscoveryTelemetryEnabled: readBool(
        RemoteConfigKeys.productDiscoveryTelemetryEnabled,
        d.productDiscoveryTelemetryEnabled,
      ),
    );
  }

  /// بناء اللقطة مباشرة من خريطة قيم (مفيدة جداً في الاختبارات المعزولة).
  factory AppRemoteConfig.fromMap(
    Map<String, Object?> map, {
    AppRemoteConfig? baseDefaults,
  }) {
    return AppRemoteConfig.fromReaders(
      baseDefaults: baseDefaults ?? const AppRemoteConfig(),
      readBool: (key, fallback) {
        final v = map[key];
        if (v is bool) return v;
        if (v is String) {
          if (v.toLowerCase() == 'true') return true;
          if (v.toLowerCase() == 'false') return false;
        }
        return fallback;
      },
      readInt: (key, fallback) {
        final v = map[key];
        if (v is int) return v;
        if (v is num) return v.toInt();
        if (v is String) return int.tryParse(v.trim()) ?? fallback;
        return fallback;
      },
      readString: (key, fallback) {
        final v = map[key];
        if (v == null) return fallback;
        return v.toString();
      },
    );
  }

  // Fields
  final bool maintenanceModeEnabled;
  final bool maintenanceCheckoutOnlyDisabled;
  final String maintenanceTitleAr;
  final String maintenanceMessageAr;
  final String maintenanceEtaIso;
  final bool maintenanceWhatsappEnabled;

  final String minRequiredVersion;
  final int minRequiredBuild;
  final String latestRecommendedVersion;
  final int latestRecommendedBuild;
  final String blockedBuildsCsv;
  final int softUpdateCooldownHours;
  final String storeUrlAndroid;
  final String storeUrlIos;
  final String updateTitleAr;
  final String updateBodyAr;

  final bool appCheckClientEnabled;
  final bool appCheckDiagnosticsUploadEnabled;
  final int appCheckRateLimitCooldownSec;
  final bool networkCustomHttp2Enabled;
  final bool networkHttp3Enabled;
  final bool featureRegistrationEnabled;
  final int otpResendCooldownSeconds;

  final String supportWhatsapp;
  final String supportPhone;
  final String supportEmail;
  final String supportWhatsappPrefillAr;
  final String termsUrl;
  final String privacyPolicyUrl;
  final String accountDeletionWebUrl;
  final String socialLinksJson;
  final bool featureHelpCenterEnabled;
  final String helpCenterTitleAr;
  final String helpCenterSubtitleAr;
  final String helpFaqItemsJson;
  final String operationalBannerJson;

  final String authPhoneRegex;
  final String authPhoneValidationMsgAr;

  final bool featureLanguageSwitcherEnabled;
  final bool featureGuestModeEnabled;
  final bool featureOnboardingEnabled;
  final bool featureCartCouponEnabled;
  final bool featureFreeShippingMeterEnabled;
  final bool featureProductReviewsEnabled;
  final bool featureListingInlineAdsEnabled;
  final bool feature2faEnabled;
  final bool featureBiometricAuthEnabled;
  final bool featureReorderEnabled;
  final String homeSectionsVisibilityJson;
  final bool bannerAutoplayEnabled;
  final int bannerAutoplayIntervalMs;

  final bool placesPaidSdkEnabled;
  final int placesMinQueryChars;
  final String placesCountriesCsv;
  final bool featureGoogleMapsPickerEnabled;
  final String locationCityPresetsJson;

  final int remoteCacheEpoch;
  final int homeCacheMaxAgeHours;
  final String mediaCdnBaseUrl;
  final int apiTimeoutSeconds;
  final int defaultPageSize;
  final int slowRequestThresholdMs;
  final int receiptUploadMaxDimension;
  final int receiptUploadQuality;

  final String searchTrendingTermsJson;
  final bool searchRemoteSuggestionsEnabled;
  final int searchMinQueryLength;
  final int searchSuggestionsLimit;

  final bool analyticsEnabled;
  final String analyticsCurrencyCode;
  final bool crashlyticsEnabled;
  final bool fcmAutoPromptOnStartup;
  final String fcmPublicTopicsJson;
  final bool fcmCartReminderEnabled;
  final bool postOrderReviewPromptEnabled;
  final bool productDiscoveryEnabled;
  final bool productDiscoveryTelemetryEnabled;

  /// تحويل اللقطة إلى خريطة قيم افتراضية صالحة لـ `FirebaseRemoteConfig.setDefaults`.
  Map<String, dynamic> toDefaultsMap() {
    return <String, dynamic>{
      RemoteConfigKeys.maintenanceModeEnabled: maintenanceModeEnabled,
      RemoteConfigKeys.maintenanceCheckoutOnlyDisabled:
          maintenanceCheckoutOnlyDisabled,
      RemoteConfigKeys.maintenanceTitleAr: maintenanceTitleAr,
      RemoteConfigKeys.maintenanceMessageAr: maintenanceMessageAr,
      RemoteConfigKeys.maintenanceEtaIso: maintenanceEtaIso,
      RemoteConfigKeys.maintenanceWhatsappEnabled: maintenanceWhatsappEnabled,
      RemoteConfigKeys.minRequiredVersion: minRequiredVersion,
      RemoteConfigKeys.minRequiredBuild: minRequiredBuild,
      RemoteConfigKeys.latestRecommendedVersion: latestRecommendedVersion,
      RemoteConfigKeys.latestRecommendedBuild: latestRecommendedBuild,
      RemoteConfigKeys.blockedBuildsCsv: blockedBuildsCsv,
      RemoteConfigKeys.softUpdateCooldownHours: softUpdateCooldownHours,
      RemoteConfigKeys.storeUrlAndroid: storeUrlAndroid,
      RemoteConfigKeys.storeUrlIos: storeUrlIos,
      RemoteConfigKeys.updateTitleAr: updateTitleAr,
      RemoteConfigKeys.updateBodyAr: updateBodyAr,
      RemoteConfigKeys.appCheckClientEnabled: appCheckClientEnabled,
      RemoteConfigKeys.appCheckDiagnosticsUploadEnabled:
          appCheckDiagnosticsUploadEnabled,
      RemoteConfigKeys.appCheckRateLimitCooldownSec:
          appCheckRateLimitCooldownSec,
      RemoteConfigKeys.networkCustomHttp2Enabled: networkCustomHttp2Enabled,
      RemoteConfigKeys.networkHttp3Enabled: networkHttp3Enabled,
      RemoteConfigKeys.featureRegistrationEnabled: featureRegistrationEnabled,
      RemoteConfigKeys.otpResendCooldownSeconds: otpResendCooldownSeconds,
      RemoteConfigKeys.supportWhatsapp: supportWhatsapp,
      RemoteConfigKeys.supportPhone: supportPhone,
      RemoteConfigKeys.supportEmail: supportEmail,
      RemoteConfigKeys.supportWhatsappPrefillAr: supportWhatsappPrefillAr,
      RemoteConfigKeys.termsUrl: termsUrl,
      RemoteConfigKeys.privacyPolicyUrl: privacyPolicyUrl,
      RemoteConfigKeys.accountDeletionWebUrl: accountDeletionWebUrl,
      RemoteConfigKeys.socialLinksJson: socialLinksJson,
      RemoteConfigKeys.featureHelpCenterEnabled: featureHelpCenterEnabled,
      RemoteConfigKeys.helpCenterTitleAr: helpCenterTitleAr,
      RemoteConfigKeys.helpCenterSubtitleAr: helpCenterSubtitleAr,
      RemoteConfigKeys.helpFaqItemsJson: helpFaqItemsJson,
      RemoteConfigKeys.operationalBannerJson: operationalBannerJson,
      RemoteConfigKeys.authPhoneRegex: authPhoneRegex,
      RemoteConfigKeys.authPhoneValidationMsgAr: authPhoneValidationMsgAr,
      RemoteConfigKeys.featureLanguageSwitcherEnabled:
          featureLanguageSwitcherEnabled,
      RemoteConfigKeys.featureGuestModeEnabled: featureGuestModeEnabled,
      RemoteConfigKeys.featureOnboardingEnabled: featureOnboardingEnabled,
      RemoteConfigKeys.featureCartCouponEnabled: featureCartCouponEnabled,
      RemoteConfigKeys.featureFreeShippingMeterEnabled:
          featureFreeShippingMeterEnabled,
      RemoteConfigKeys.featureProductReviewsEnabled:
          featureProductReviewsEnabled,
      RemoteConfigKeys.featureListingInlineAdsEnabled:
          featureListingInlineAdsEnabled,
      RemoteConfigKeys.feature2faEnabled: feature2faEnabled,
      RemoteConfigKeys.featureBiometricAuthEnabled: featureBiometricAuthEnabled,
      RemoteConfigKeys.featureReorderEnabled: featureReorderEnabled,
      RemoteConfigKeys.homeSectionsVisibilityJson: homeSectionsVisibilityJson,
      RemoteConfigKeys.bannerAutoplayEnabled: bannerAutoplayEnabled,
      RemoteConfigKeys.bannerAutoplayIntervalMs: bannerAutoplayIntervalMs,
      RemoteConfigKeys.placesPaidSdkEnabled: placesPaidSdkEnabled,
      RemoteConfigKeys.placesMinQueryChars: placesMinQueryChars,
      RemoteConfigKeys.placesCountriesCsv: placesCountriesCsv,
      RemoteConfigKeys.featureGoogleMapsPickerEnabled:
          featureGoogleMapsPickerEnabled,
      RemoteConfigKeys.locationCityPresetsJson: locationCityPresetsJson,
      RemoteConfigKeys.remoteCacheEpoch: remoteCacheEpoch,
      RemoteConfigKeys.homeCacheMaxAgeHours: homeCacheMaxAgeHours,
      RemoteConfigKeys.mediaCdnBaseUrl: mediaCdnBaseUrl,
      RemoteConfigKeys.apiTimeoutSeconds: apiTimeoutSeconds,
      RemoteConfigKeys.defaultPageSize: defaultPageSize,
      RemoteConfigKeys.slowRequestThresholdMs: slowRequestThresholdMs,
      RemoteConfigKeys.receiptUploadMaxDimension: receiptUploadMaxDimension,
      RemoteConfigKeys.receiptUploadQuality: receiptUploadQuality,
      RemoteConfigKeys.searchTrendingTermsJson: searchTrendingTermsJson,
      RemoteConfigKeys.searchRemoteSuggestionsEnabled:
          searchRemoteSuggestionsEnabled,
      RemoteConfigKeys.searchMinQueryLength: searchMinQueryLength,
      RemoteConfigKeys.searchSuggestionsLimit: searchSuggestionsLimit,
      RemoteConfigKeys.analyticsEnabled: analyticsEnabled,
      RemoteConfigKeys.analyticsCurrencyCode: analyticsCurrencyCode,
      RemoteConfigKeys.crashlyticsEnabled: crashlyticsEnabled,
      RemoteConfigKeys.fcmAutoPromptOnStartup: fcmAutoPromptOnStartup,
      RemoteConfigKeys.fcmPublicTopicsJson: fcmPublicTopicsJson,
      RemoteConfigKeys.fcmCartReminderEnabled: fcmCartReminderEnabled,
      RemoteConfigKeys.postOrderReviewPromptEnabled:
          postOrderReviewPromptEnabled,
      RemoteConfigKeys.productDiscoveryEnabled: productDiscoveryEnabled,
      RemoteConfigKeys.productDiscoveryTelemetryEnabled:
          productDiscoveryTelemetryEnabled,
    };
  }

  // ---------------------------------------------------------------------------
  // Derived Typed Helpers
  // ---------------------------------------------------------------------------

  OperationalBannerConfig get operationalBanner =>
      OperationalBannerConfig.fromJsonString(operationalBannerJson);

  HomeSectionsVisibility get homeSectionsVisibility =>
      HomeSectionsVisibility.fromJsonString(homeSectionsVisibilityJson);

  /// مجموعة أرقام البناء المحظورة صراحةً.
  Set<int> get blockedBuilds {
    if (blockedBuildsCsv.trim().isEmpty) return const <int>{};
    return blockedBuildsCsv
        .split(',')
        .map((e) => int.tryParse(e.trim()))
        .whereType<int>()
        .toSet();
  }

  /// روابط منصات التواصل الاجتماعي المفعلة والصحيحة فقط (تُخفى المنصات الفارغة تلقائياً).
  Map<String, String> get activeSocialLinks {
    final base = <String, String>{
      'instagram': AppEnv.socialInstagramUrl,
      'facebook': AppEnv.socialFacebookUrl,
      'tiktok': AppEnv.socialTikTokUrl,
      'youtube': AppEnv.socialYouTubeUrl,
      'threads': AppEnv.socialThreadsUrl,
      'x': AppEnv.socialXUrl,
      'snapchat': AppEnv.socialSnapchatUrl,
    };

    if (socialLinksJson.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(socialLinksJson);
        if (decoded is Map) {
          for (final entry in decoded.entries) {
            base[entry.key.toString().trim().toLowerCase()] =
                (entry.value ?? '').toString().trim();
          }
        }
      } catch (_) {}
    }

    final active = <String, String>{};
    for (final entry in base.entries) {
      final uri = Uri.tryParse(entry.value.trim());
      if (uri != null &&
          (uri.scheme == 'https' || uri.scheme == 'http') &&
          uri.host.isNotEmpty) {
        active[entry.key] = entry.value.trim();
      }
    }
    return active;
  }

  /// قائمة الأسئلة الشائعة المخصصة عن بُعد (تدعم تفعيل/تعطيل كل سؤال فردياً عبر `"enabled": false`).
  List<RemoteFaqEntry> get customFaqEntries {
    if (helpFaqItemsJson.trim().isEmpty) return const [];
    try {
      final decoded = jsonDecode(helpFaqItemsJson);
      if (decoded is! List) return const [];
      final items = <RemoteFaqEntry>[];
      for (final raw in decoded) {
        if (raw is Map) {
          if (raw['enabled'] == false) continue;
          final q = (raw['question'] ?? '').toString().trim();
          final a = (raw['answer'] ?? '').toString().trim();
          if (q.isNotEmpty && a.isNotEmpty) {
            items.add(RemoteFaqEntry(question: q, answer: a));
          }
        }
      }
      return items;
    } catch (_) {
      return const [];
    }
  }

  /// قائمة المدن السريعة المخصصة للخريطة (فارغة تعني استخدام المدن اليمنية الست الافتراضية).
  List<RemoteCityPreset> get customCityPresets {
    if (locationCityPresetsJson.trim().isEmpty) return const [];
    try {
      final decoded = jsonDecode(locationCityPresetsJson);
      if (decoded is! List) return const [];
      final presets = <RemoteCityPreset>[];
      for (final raw in decoded) {
        if (raw is Map) {
          final name = (raw['name'] ?? '').toString().trim();
          final lat = (raw['lat'] as num?)?.toDouble();
          final lng = (raw['lng'] as num?)?.toDouble();
          if (name.isNotEmpty && lat != null && lng != null) {
            presets.add(RemoteCityPreset(name: name, lat: lat, lng: lng));
          }
        }
      }
      return presets;
    } catch (_) {
      return const [];
    }
  }

  /// كلمات البحث الرائجة المقترحة في شاشة البحث.
  List<String> get searchTrendingTerms {
    if (searchTrendingTermsJson.trim().isEmpty) return const [];
    try {
      final decoded = jsonDecode(searchTrendingTermsJson);
      if (decoded is! List) return const [];
      return decoded
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList(growable: false);
    } catch (_) {
      return const [];
    }
  }

  /// مواضيع FCM العامة للاشتراك التلقائي.
  List<String> get fcmPublicTopics {
    const fallback = <String>['all_customers', 'promotions'];
    if (fcmPublicTopicsJson.trim().isEmpty) return fallback;
    try {
      final decoded = jsonDecode(fcmPublicTopicsJson);
      if (decoded is! List) return fallback;
      final topics = decoded
          .map((e) => e.toString().trim())
          .where(
            (e) =>
                e.isNotEmpty &&
                RegExp(r'^[a-zA-Z0-9-_.~%]{1,120}$').hasMatch(e),
          )
          .toList(growable: false);
      return topics.isEmpty ? fallback : topics;
    } catch (_) {
      return fallback;
    }
  }

  /// رموز الدول المسموحة في البحث الجغرافي عبر Google Places.
  List<String> get placesAllowedCountries {
    final parsed = placesCountriesCsv
        .split(',')
        .map((e) => e.trim().toUpperCase())
        .where((e) => e.length == 2)
        .toList(growable: false);
    return parsed.isEmpty ? const <String>['YE'] : parsed;
  }

  /// رابط المتجر المناسب للمنصة الحالية.
  String storeUrlForPlatform(TargetPlatform platform) {
    if (platform == TargetPlatform.iOS || platform == TargetPlatform.macOS) {
      return storeUrlIos.isNotEmpty ? storeUrlIos : storeUrlAndroid;
    }
    return storeUrlAndroid.isNotEmpty ? storeUrlAndroid : storeUrlIos;
  }

  /// تطبيع رقم البناء لمعالجة إضافة `1000 * ABI_VERSION` تلقائياً في نسخ Split-per-ABI على أندرويد.
  static int normalizeBuildNumber(int rawBuild, {int referenceBuild = 1}) {
    if (referenceBuild < 1000 && rawBuild >= 1000 && rawBuild < 5000) {
      final abiPrefix = rawBuild ~/ 1000;
      final baseBuild = rawBuild % 1000;
      if (abiPrefix >= 1 && abiPrefix <= 4 && baseBuild > 0) {
        return baseBuild;
      }
    }
    return rawBuild;
  }

  /// مقارنة إصدارين دلاليين مثل `1.0.2` و `1.1.0` (يعيد سالباً إذا كان `a < b`).
  static int compareSemver(String a, String b) {
    List<int> parseParts(String v) {
      final clean = v.split('+').first.split('-').first.trim();
      final rawParts = clean.split('.');
      return List<int>.generate(3, (i) {
        if (i >= rawParts.length) return 0;
        return int.tryParse(rawParts[i].trim()) ?? 0;
      });
    }

    final pa = parseParts(a);
    final pb = parseParts(b);
    for (var i = 0; i < 3; i++) {
      if (pa[i] != pb[i]) return pa[i].compareTo(pb[i]);
    }
    return 0;
  }

  /// تقييم حالة التحديث المطلوبة (إجباري / اختياري / محدّث) للإصدار الحالي.
  AppUpdateStatus evaluateUpdateStatus({
    required String currentVersion,
    required int rawBuildNumber,
  }) {
    final maxReference = minRequiredBuild > latestRecommendedBuild
        ? minRequiredBuild
        : latestRecommendedBuild;
    final normalizedBuild = normalizeBuildNumber(
      rawBuildNumber,
      referenceBuild: maxReference,
    );

    final blocked = blockedBuilds;
    if (blocked.contains(rawBuildNumber) || blocked.contains(normalizedBuild)) {
      return AppUpdateStatus.forceUpdateRequired;
    }

    if (compareSemver(currentVersion, minRequiredVersion) < 0 ||
        normalizedBuild < minRequiredBuild) {
      return AppUpdateStatus.forceUpdateRequired;
    }

    if (compareSemver(currentVersion, latestRecommendedVersion) < 0 ||
        normalizedBuild < latestRecommendedBuild) {
      return AppUpdateStatus.softUpdateAvailable;
    }

    return AppUpdateStatus.upToDate;
  }
}

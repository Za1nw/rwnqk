import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Centralized Environment Variables Configuration via flutter_dotenv.
class AppEnv {
  AppEnv._();

  static String _safeGet(String key, String fallback) {
    if (!dotenv.isInitialized) return fallback;
    return dotenv.get(key, fallback: fallback);
  }

  // App & Environment
  static String get appName => _safeGet('APP_NAME', 'رونقك');
  static String get appEnv => _safeGet('APP_ENV', 'development');
  static String get appLocale => _safeGet('APP_LOCALE', 'ar_YE');
  static bool get enableDebugLogs =>
      _safeGet('ENABLE_DEBUG_LOGS', 'true').toLowerCase() == 'true';
  static bool get enableAppCheck =>
      _safeGet('ENABLE_APP_CHECK', 'true').toLowerCase() == 'true';

  static bool get isDevelopment => appEnv.toLowerCase() == 'development';
  static bool get isStaging => appEnv.toLowerCase() == 'staging';
  static bool get isProduction => appEnv.toLowerCase() == 'production';

  // API & Networking
  static String get apiBaseUrl {
    final url = _safeGet('API_BASE_URL', 'http://192.168.8.138:8080');
    final uri = Uri.tryParse(url);
    final usesHttps =
        uri != null &&
        uri.scheme.toLowerCase() == 'https' &&
        uri.host.isNotEmpty;
    if ((kReleaseMode || isProduction) && !usesHttps) {
      throw StateError(
        'API_BASE_URL must be a valid HTTPS URL in production builds.',
      );
    }
    return url;
  }

  static String get baseUrl {
    final url = _safeGet('BASE_URL', 'http://192.168.8.138:8080');
    final uri = Uri.tryParse(url);
    final usesHttps =
        uri != null &&
        uri.scheme.toLowerCase() == 'https' &&
        uri.host.isNotEmpty;
    if ((kReleaseMode || isProduction) && !usesHttps) {
      throw StateError(
        'API_BASE_URL must be a valid HTTPS URL in production builds.',
      );
    }
    return url;
  }

  static int get apiTimeoutSeconds =>
      int.tryParse(_safeGet('API_TIMEOUT_SECONDS', '30')) ?? 30;
  static String get apiVersionPrefix =>
      _safeGet('API_VERSION_PREFIX', '/api/v1');
  static String get customerAuthPrefix =>
      _safeGet('CUSTOMER_AUTH_PREFIX', '/api/v1/customer/auth');
  static String get geoLookupPrefix =>
      _safeGet('GEO_LOOKUP_PREFIX', '/api/v1/geo');
  static String get googleMapsApiKey => _safeGet('GOOGLE_MAPS_API_KEY', '');

  static String get webBaseUrl {
    final raw = _safeGet('WEB_BASE_URL', 'https://rwnqk.com').trim();
    return raw.endsWith('/') ? raw.substring(0, raw.length - 1) : raw;
  }

  // Features & Mock Data
  static bool get enableMockData {
    // في وضع الإصدار النهائي (Release Mode) أو بيئة الإنتاج: يُحظر تماماً تفعيل الموك
    if (kReleaseMode || isProduction) return false;

    final configured = _safeGet('ENABLE_MOCK_DATA', '').toLowerCase();
    if (configured == 'true') return true;

    // تعطيل الموك والبيانات الوهمية افتراضياً للاعتماد الكامل على بيانات السيرفر الحقيقية
    return false;
  }

  static int get defaultPageSize =>
      int.tryParse(_safeGet('DEFAULT_PAGE_SIZE', '15')) ?? 15;

  static const int _defaultProductDetailsMaxStack = 5;

  /// Maximum number of stacked Product Details screens allowed.
  /// Falls back to [_defaultProductDetailsMaxStack] if missing or `< 1`.
  static int get productDetailsMaxStack {
    final parsed = int.tryParse(
      _safeGet(
        'PRODUCT_DETAILS_MAX_STACK',
        '$_defaultProductDetailsMaxStack',
      ).trim(),
    );
    if (parsed == null || parsed < 1) {
      return _defaultProductDetailsMaxStack;
    }
    return parsed;
  }

  // Support Contacts
  static String get supportWhatsapp =>
      _safeGet('SUPPORT_WHATSAPP', '+967771508902');
  static String get supportEmail =>
      _safeGet('SUPPORT_EMAIL', 'support@rwnaqk.com');
  static String get supportPhone => _safeGet('SUPPORT_PHONE', '+967771508902');
  static String get socialInstagramUrl =>
      _safeGet('SOCIAL_INSTAGRAM_URL', 'https://www.instagram.com/rwnqk.stor/');
  static String get socialFacebookUrl => _safeGet('SOCIAL_FACEBOOK_URL', '');
  static String get socialTikTokUrl => _safeGet(
    'SOCIAL_TIKTOK_URL',
    'https://www.tiktok.com/@.rwnqk?_r=1&_t=ZS-9BxW3y7N8an',
  );
  static String get socialYouTubeUrl => _safeGet('SOCIAL_YOUTUBE_URL', '');
  static String get socialThreadsUrl =>
      _safeGet('SOCIAL_THREADS_URL', 'https://www.threads.com/@rwnqk.stor');
  static String get socialXUrl =>
      _safeGet('SOCIAL_X_URL', 'https://x.com/rwnqkstor');
  static String get socialSnapchatUrl => _safeGet(
    'SOCIAL_SNAPCHAT_URL',
    'https://www.snapchat.com/add/rwnqk.stor?share_id=foX3NBYZJgA&locale=ar-OM',
  );

  // Legal URLs
  static String get termsUrl =>
      _safeGet('TERMS_URL', 'https://rwnqk.com/terms');
  static String get privacyPolicyUrl =>
      _safeGet('PRIVACY_POLICY_URL', 'https://rwnqk.com/privacy-policy');

  // Storage Keys
  static String get storageAuthTokenKey =>
      _safeGet('STORAGE_AUTH_TOKEN_KEY', 'auth_token');
  static String get storageOnboardingKey =>
      _safeGet('STORAGE_ONBOARDING_KEY', 'onboarding_seen');
}

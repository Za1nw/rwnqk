import 'package:rwnaqk_frontend/core/constants/app_env.dart';
import 'package:rwnaqk_frontend/core/services/firebase/firebase_remote_config_service.dart';

/// Shared pure-Dart helper for normalizing media URLs against [AppEnv.apiBaseUrl]
/// or an optional remote `media_cdn_base_url` override.
abstract final class AppImageUrlUtils {
  /// Resolves relative paths and rewrites local/matching-host URLs (stripping
  /// stale ports such as `:8000` when [AppEnv.apiBaseUrl] has no port).
  static String resolveImageUrl(String? raw) {
    if (raw == null || raw.trim().isEmpty) return '';
    final url = raw.trim();
    final apiBaseUrl = AppEnv.apiBaseUrl.trim();
    final cdnOverride = FirebaseRemoteConfigService
        .instance
        .current
        .mediaCdnBaseUrl
        .trim();
    final cdnUri = cdnOverride.isNotEmpty ? Uri.tryParse(cdnOverride) : null;
    final hasValidCdn =
        cdnUri != null &&
        cdnUri.hasAuthority &&
        (cdnUri.scheme == 'https' || cdnUri.scheme == 'http');
    final baseUrl = hasValidCdn ? cdnOverride : apiBaseUrl;
    if (baseUrl.isEmpty) return url;

    final baseUri = Uri.tryParse(baseUrl);
    final apiUri = Uri.tryParse(apiBaseUrl);
    final imgUri = Uri.tryParse(url);
    if (baseUri == null || !baseUri.hasAuthority || imgUri == null) {
      return url;
    }

    if (!imgUri.hasScheme && !imgUri.hasAuthority) {
      return baseUri.resolveUri(imgUri).toString();
    }

    final imgHost = imgUri.host.toLowerCase();
    final isLocalHost =
        imgHost == 'localhost' ||
        imgHost == '0.0.0.0' ||
        imgHost == '::1' ||
        imgHost.startsWith('127.');
    final isApiHost =
        imgHost == baseUri.host.toLowerCase() ||
        (apiUri != null &&
            apiUri.hasAuthority &&
            imgHost == apiUri.host.toLowerCase());
    if (!isLocalHost && !isApiHost) {
      return url;
    }

    // Build a fresh Uri instead of Uri.replace(port: null), which keeps the old port.
    return Uri(
      scheme: baseUri.scheme,
      host: baseUri.host,
      port: baseUri.hasPort ? baseUri.port : null,
      path: imgUri.path,
      query: imgUri.hasQuery ? imgUri.query : null,
      fragment: imgUri.hasFragment ? imgUri.fragment : null,
    ).toString();
  }
}

import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/constants/app_env.dart';
import 'package:rwnaqk_frontend/core/services/cache/app_image_cache_manager.dart';
import 'package:rwnaqk_frontend/core/services/cache/app_image_storage_service.dart';
import 'package:rwnaqk_frontend/core/services/cache/image_cache_config.dart';

/// مكون موحد ومركزي لعرض الصور الشبكية مع كاش محلي محدد الحجم (100 MB) وتحسين استهلاك الذاكرة
class AppNetworkImage extends StatelessWidget {
  static const String fallbackAssetPath =
      'assets/images/rwnaqk_image_placeholder.jpg';

  final String url;
  final BoxFit fit;
  final double? width;
  final double? height;
  final BorderRadius? borderRadius;
  final Alignment alignment;
  final Color? color;
  final BlendMode? colorBlendMode;
  final FilterQuality filterQuality;
  final Widget? loadingWidget;
  final Widget? errorWidget;
  final Color? backgroundColor;

  /// تخصيص أبعاد فك التشفير في الذاكرة العشوائية يدوياً إن رغب المطور
  final int? memCacheWidth;
  final int? memCacheHeight;

  const AppNetworkImage({
    super.key,
    required this.url,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.borderRadius,
    this.alignment = Alignment.center,
    this.color,
    this.colorBlendMode,
    this.filterQuality = FilterQuality.medium,
    this.loadingWidget,
    this.errorWidget,
    this.backgroundColor,
    this.memCacheWidth,
    this.memCacheHeight,
  });

  /// حساب العرض المناسب لفك التشفير في الرام لتفادي استهلاك الذاكرة OOM مع مراعاة كثافة الشاشة الحقيقية
  int? _resolveMemCacheWidth(BuildContext context) {
    if (memCacheWidth != null) return memCacheWidth;
    if (width != null && width!.isFinite && width! > 0) {
      final dpr = (MediaQuery.maybeDevicePixelRatioOf(context) ?? 2.0).clamp(1.0, 4.0);
      final calculated = (width! * dpr).round();
      return calculated.clamp(100, ImageCacheConfig.defaultMaxMemCacheWidth);
    }
    return ImageCacheConfig.defaultMaxMemCacheWidth;
  }

  /// حساب الارتفاع المناسب لفك التشفير في الرام
  int? _resolveMemCacheHeight(BuildContext context) {
    if (memCacheHeight != null) return memCacheHeight;
    if (height != null && height!.isFinite && height! > 0) {
      final dpr = (MediaQuery.maybeDevicePixelRatioOf(context) ?? 2.0).clamp(1.0, 4.0);
      final calculated = (height! * dpr).round();
      return calculated.clamp(100, ImageCacheConfig.defaultMaxMemCacheWidth);
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final bgColor = backgroundColor ?? context.card;

    Widget buildPlaceholder() {
      
      return Container(
        width: width,
        height: height,
        color: bgColor,
        alignment: Alignment.center,
        child: loadingWidget ??
            SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(context.primary),
              ),
            ),
      );
    }

    Widget buildError() {
      if (errorWidget != null) {
        return Container(
          width: width,
          height: height,
          color: bgColor,
          alignment: Alignment.center,
          child: errorWidget,
        );
      }

      return Container(
        width: width,
        height: height,
        color: bgColor,
        alignment: Alignment.center,
        child: Image.asset(
          fallbackAssetPath,
          width: width,
          height: height,
          fit: BoxFit.cover,
          filterQuality: FilterQuality.low,
          errorBuilder: (_, _, _) => Icon(
            Icons.image_not_supported_outlined,
            size: 22,
            color: context.mutedForeground.withValues(alpha: 0.8),
          ),
        ),
      );
    }

    var resolvedUrl = _resolveImageUrl(url);
    if (resolvedUrl.contains('format=svg')) {
      resolvedUrl = resolvedUrl.replaceAll('format=svg', 'format=png');
    }

    if (resolvedUrl.isEmpty || resolvedUrl.toLowerCase().endsWith('.svg')) {
      if (kDebugMode) {
        final reason = resolvedUrl.isEmpty ? 'empty-url' : 'unsupported-svg';
        final safePath = Uri.tryParse(resolvedUrl)?.path ?? '';
        debugPrint('[AppNetworkImage] Skipped image ($reason) path=$safePath');
      }
      return buildError();
    }

    // صيانة كاش الصور في الخلفية مع كبح زمني وفحص سريع لسقف المساحة
    unawaited(AppImageStorageService.instance.runMaintenanceIfNeeded());
    unawaited(AppImageStorageService.instance.checkAndEvictIfOverLimit());

    final imageWidget = CachedNetworkImage(
      imageUrl: resolvedUrl,
      cacheManager: AppImageCacheManager.instance,
      width: width,
      height: height,
      fit: fit,
      alignment: alignment,
      color: color,
      colorBlendMode: colorBlendMode,
      filterQuality: filterQuality,
      memCacheWidth: _resolveMemCacheWidth(context),
      memCacheHeight: _resolveMemCacheHeight(context),
      maxWidthDiskCache: 1440,
      maxHeightDiskCache: 1440,
      fadeInDuration: const Duration(milliseconds: 180),
      fadeOutDuration: const Duration(milliseconds: 120),
      placeholder: (_, _) => buildPlaceholder(),
      errorListener: (error) {
        if (kDebugMode) {
          final parsed = Uri.tryParse(resolvedUrl);
          final safeUrl = (parsed != null && parsed.host.isNotEmpty)
              ? '${parsed.scheme}://${parsed.host}${parsed.path}'
              : '<invalid-url>';
          debugPrint(
            '[AppNetworkImage] FAILED url=$safeUrl '
            'type=${error.runtimeType} error=$error',
          );
        }
      },
      errorWidget: (_, _, _) => buildError(),
    );

    if (borderRadius == null) return imageWidget;

    return ClipRRect(
      borderRadius: borderRadius!,
      child: imageWidget,
    );
  }

  String _resolveImageUrl(String value) {
    final rawUrl = value.trim();
    if (rawUrl.isEmpty) return '';

    final apiBase = Uri.tryParse(AppEnv.apiBaseUrl);
    final imageUri = Uri.tryParse(rawUrl);
    if (apiBase == null || apiBase.host.isEmpty || imageUri == null) {
      return rawUrl;
    }

    if (!imageUri.hasScheme && !imageUri.hasAuthority) {
      return apiBase.resolveUri(imageUri).toString();
    }

    final imageHost = imageUri.host.toLowerCase();
    final isLocalHost =
        imageHost == 'localhost' ||
        imageHost == '0.0.0.0' ||
        imageHost == '::1' ||
        imageHost.startsWith('127.');
    final isApiHost = imageHost == apiBase.host.toLowerCase();
    if (!isLocalHost && !isApiHost) return rawUrl;

    return Uri(
      scheme: apiBase.scheme,
      host: apiBase.host,
      port: apiBase.hasPort ? apiBase.port : null,
      path: imageUri.path,
      query: imageUri.hasQuery ? imageUri.query : null,
      fragment: imageUri.hasFragment ? imageUri.fragment : null,
    ).toString();
  }
}

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/routing/app_nav.dart';
import 'package:rwnaqk_frontend/core/services/firebase/firebase_remote_config_service.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_banner_item.dart';
import 'package:rwnaqk_frontend/routes/app_routes.dart';

/// تنفيذ الإجراء المرتبط بالبانر بشكل موحد عبر جميع مواضع العرض.
/// عند الضغط على بانر فئة أثناء التواجد داخل شاشة المنتجات، يتم استبدال الشاشة الحالية
/// بدل تكديس شاشات متتالية إلى ما لا نهاية، مع تمرير تفاصيل العرض لتوضيح السياق للمستخدم.
void handleBannerTap(HomeBannerItem banner, {BuildContext? context}) {
  final value = banner.linkValue?.trim() ?? '';
  if (value.isEmpty) return;

  if (banner.linkType == 'product') {
    AppNav.toNamed(AppRoutes.product, arguments: {'productId': value});
  } else if (banner.linkType == 'category') {
    final title = banner.titleKey.tr.trim();
    final subtitle = banner.subtitleKey.tr.trim();
    final badge = banner.badgeKey.tr.trim();
    final imageUrl = banner.imageUrl.trim();
    final arguments = <String, dynamic>{
      'categoryId': value,
      'source': 'banner_offer',
      if (title.isNotEmpty) 'title': title,
      if (subtitle.isNotEmpty) 'subtitle': subtitle,
      if (badge.isNotEmpty) 'badge': badge,
      if (imageUrl.isNotEmpty) 'bannerImageUrl': imageUrl,
      if (banner.id.isNotEmpty) 'bannerId': banner.id,
    };

    AppNav.toNamed(AppRoutes.listing, arguments: arguments);
  }
}

/// التحقق من أن البانر يحتوي على محتوى صالح للعرض (صورة أو نص).
bool isRenderableBanner(HomeBannerItem banner) {
  return banner.imageUrl.trim().isNotEmpty ||
      banner.titleKey.trim().isNotEmpty ||
      banner.subtitleKey.trim().isNotEmpty;
}

/// تصفية قائمة البانرات للإبقاء على العناصر الصالحة فقط مع منع التكرار.
List<HomeBannerItem> filterValidBanners(
  List<HomeBannerItem> banners, {
  String? excludeCategoryId,
}) {
  final seen = <String>{};
  final result = <HomeBannerItem>[];

  for (final banner in banners) {
    if (!isRenderableBanner(banner)) continue;
    if (banner.id.isNotEmpty && !seen.add(banner.id)) continue;
    result.add(banner);
  }

  if (excludeCategoryId != null &&
      excludeCategoryId.isNotEmpty &&
      result.length > 1) {
    final preferred = result
        .where(
          (b) =>
              !(b.linkType == 'category' && b.linkValue == excludeCategoryId),
        )
        .toList();
    if (preferred.isNotEmpty) {
      return preferred;
    }
  }

  return result;
}

class BannerImagePlaceholder extends StatelessWidget {
  final IconData icon;
  const BannerImagePlaceholder({
    super.key,
    this.icon = Icons.local_offer_outlined,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [Color(0xFF4A0322), Color(0xFF280112)],
        ),
      ),
      child: Center(
        child: Icon(
          icon,
          color: Colors.white.withValues(alpha: 0.45),
          size: 32,
        ),
      ),
    );
  }
}

/// Mixin مشترك لإدارة التشغيل التلقائي للبانرات مع مراعاة:
/// - إيقاف المؤقت أثناء سحب المستخدم وإعادة ضبطه بعد الانتهاء.
/// - إيقاف المؤقت عند مغادرة الشاشة (Route غير نشطة) أو انتقال التطبيق للخلفية.
/// - احترام إعداد تقليل الحركة (disableAnimations).
/// - تنظيف جميع الموارد في dispose.
mixin BannerAutoPlayMixin<T extends StatefulWidget>
    on State<T>, WidgetsBindingObserver {
  Timer? _autoPlayTimer;
  bool _isDragging = false;
  bool _isAppForeground = true;

  PageController? get bannerPageController;
  int get bannerItemCount;
  int get currentBannerIndex;
  bool get isAutoPlayEnabled;
  Duration get autoPlayInterval => Duration(
    milliseconds:
        FirebaseRemoteConfigService.instance.current.bannerAutoplayIntervalMs,
  );
  Duration get autoPlayAnimationDuration => const Duration(milliseconds: 480);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final foreground = state == AppLifecycleState.resumed;
    if (_isAppForeground == foreground) return;
    _isAppForeground = foreground;
    if (foreground) {
      restartAutoPlay();
    } else {
      stopAutoPlay();
    }
  }

  void restartAutoPlay() {
    stopAutoPlay();
    final remoteAutoplay =
        FirebaseRemoteConfigService.instance.current.bannerAutoplayEnabled;
    if (!isAutoPlayEnabled ||
        !remoteAutoplay ||
        bannerItemCount <= 1 ||
        !_isAppForeground) {
      return;
    }
    _autoPlayTimer = Timer.periodic(autoPlayInterval, (_) {
      if (!mounted || _isDragging || !_isAppForeground) return;
      if (MediaQuery.maybeDisableAnimationsOf(context) == true) return;
      final isCurrentRoute = ModalRoute.of(context)?.isCurrent ?? true;
      if (!isCurrentRoute) return;

      final controller = bannerPageController;
      if (controller == null || !controller.hasClients) return;

      final nextIndex = (currentBannerIndex + 1) % bannerItemCount;
      controller.animateToPage(
        nextIndex,
        duration: autoPlayAnimationDuration,
        curve: Curves.easeInOutCubic,
      );
    });
  }

  void stopAutoPlay() {
    _autoPlayTimer?.cancel();
    _autoPlayTimer = null;
  }

  bool handleBannerScrollNotification(ScrollNotification notification) {
    if (notification is ScrollStartNotification &&
        notification.dragDetails != null) {
      _isDragging = true;
      stopAutoPlay();
    } else if (notification is ScrollEndNotification && _isDragging) {
      _isDragging = false;
      restartAutoPlay();
    }
    return false;
  }

  @override
  void dispose() {
    stopAutoPlay();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}

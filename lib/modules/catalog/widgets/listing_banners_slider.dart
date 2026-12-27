import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/widgets/app_network_image.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_banner_item.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/banner_navigation.dart';

/// سلايدر بانرات بصري عريض مخصص لقائمة المنتجات (موضع `products_listing`).
/// يظهر بعد أدوات التحكم وقبل شبكة المنتجات مباشرة، مع صورة كاملة العرض وتدرج خفيف للقراءة،
/// وانتقال أفقي سلس وتلقائي يتوقف أثناء التفاعل ويُنظَّف بالكامل عند الإغلاق.
class ListingBannersSlider extends StatefulWidget {
  final List<HomeBannerItem> banners;
  final bool enableAutoPlay;

  const ListingBannersSlider({
    super.key,
    required this.banners,
    this.enableAutoPlay = true,
  });

  @override
  State<ListingBannersSlider> createState() => _ListingBannersSliderState();
}

class _ListingBannersSliderState extends State<ListingBannersSlider>
    with WidgetsBindingObserver, BannerAutoPlayMixin {
  PageController? _controller;
  int _currentIndex = 0;
  double _lastViewportFraction = 1.0;

  bool get _hasMultiple => widget.banners.length > 1;

  @override
  PageController? get bannerPageController => _controller;

  @override
  int get bannerItemCount => widget.banners.length;

  @override
  int get currentBannerIndex => _currentIndex;

  @override
  bool get isAutoPlayEnabled => widget.enableAutoPlay;

  @override
  void initState() {
    super.initState();
    _initController(viewportFraction: _hasMultiple ? 0.92 : 1.0);
    restartAutoPlay();
  }

  void _initController({required double viewportFraction}) {
    _controller?.dispose();
    _lastViewportFraction = viewportFraction;
    _controller = PageController(
      initialPage: _currentIndex.clamp(0, widget.banners.length - 1),
      viewportFraction: viewportFraction,
    );
  }

  @override
  void didUpdateWidget(covariant ListingBannersSlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldMultiple = oldWidget.banners.length > 1;
    if (oldMultiple != _hasMultiple) {
      _currentIndex = 0;
      _initController(viewportFraction: _lastViewportFraction);
    } else if (_currentIndex >= widget.banners.length) {
      _currentIndex = 0;
    }
    if (oldWidget.banners.length != widget.banners.length ||
        oldWidget.enableAutoPlay != widget.enableAutoPlay) {
      restartAutoPlay();
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.banners.isEmpty) {
      return const SizedBox.shrink();
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 720;
        final targetFraction = isWide
            ? (_hasMultiple ? 0.49 : 0.78)
            : (_hasMultiple ? 0.92 : 1.0);

        if ((_lastViewportFraction - targetFraction).abs() > 0.01) {
          _initController(viewportFraction: targetFraction);
        }

        final bannerHeight = isWide ? 192.0 : 148.0;

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: bannerHeight,
              child: NotificationListener<ScrollNotification>(
                onNotification: handleBannerScrollNotification,
                child: PageView.builder(
                  controller: _controller,
                  itemCount: widget.banners.length,
                  padEnds: false,
                  physics: _hasMultiple
                      ? const BouncingScrollPhysics()
                      : const NeverScrollableScrollPhysics(),
                  onPageChanged: (index) {
                    if (mounted) {
                      setState(() => _currentIndex = index);
                    }
                    restartAutoPlay();
                  },
                  itemBuilder: (context, index) {
                    return Padding(
                      padding: EdgeInsetsDirectional.only(
                        start: index == 0 ? 16 : 6,
                        end: index == widget.banners.length - 1 ? 16 : 6,
                      ),
                      child: _WideVisualBannerCard(
                        banner: widget.banners[index],
                        isWide: isWide,
                      ),
                    );
                  },
                ),
              ),
            ),
            if (_hasMultiple) ...[
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(widget.banners.length, (index) {
                  final active = index == _currentIndex;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 240),
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    height: 5,
                    width: active ? 18 : 5,
                    decoration: BoxDecoration(
                      color: active
                          ? context.primary
                          : context.mutedForeground.withValues(alpha: 0.28),
                      borderRadius: BorderRadius.circular(99),
                    ),
                  );
                }),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _WideVisualBannerCard extends StatelessWidget {
  final HomeBannerItem banner;
  final bool isWide;

  const _WideVisualBannerCard({required this.banner, this.isWide = false});

  @override
  Widget build(BuildContext context) {
    final title = banner.titleKey.tr.trim();
    final subtitle = banner.subtitleKey.tr.trim();
    final badge = banner.badgeKey.tr.trim();
    final hasImage = banner.imageUrl.trim().isNotEmpty;
    final hasAction = banner.hasAction;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: hasAction
            ? () => handleBannerTap(banner, context: context)
            : null,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: context.isDark
                  ? BrandColors.gold.withValues(alpha: 0.30)
                  : context.border,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(
                  alpha: context.isDark ? 0.28 : 0.08,
                ),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (hasImage)
                  AppNetworkImage(
                    url: banner.imageUrl,
                    fit: BoxFit.cover,
                    backgroundColor: BrandColors.burgundyDark,
                  )
                else
                  const BannerImagePlaceholder(),
                // تدرج لوني خفيف من جهة البداية لضمان قراءة النص مع إبراز الصورة
                Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: AlignmentDirectional.centerStart,
                      end: AlignmentDirectional.centerEnd,
                      colors: [
                        Colors.black.withValues(alpha: isWide ? 0.56 : 0.68),
                        Colors.black.withValues(alpha: isWide ? 0.22 : 0.34),
                        Colors.transparent,
                      ],
                      stops: const [0.0, 0.58, 1.0],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 16, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      if (badge.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: BrandColors.gold,
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(
                            badge,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: BrandColors.lightText,
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        )
                      else
                        const SizedBox.shrink(),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (title.isNotEmpty)
                            ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth: isWide ? 310 : 230,
                              ),
                              child: Text(
                                title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: isWide ? 17 : 15.5,
                                  height: 1.2,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          if (subtitle.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth: isWide ? 300 : 220,
                              ),
                              child: Text(
                                subtitle,
                                maxLines: isWide ? 2 : 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.88),
                                  fontSize: isWide ? 12 : 11.5,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                          if (hasAction) ...[
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.92),
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'تسوق الآن',
                                    style: TextStyle(
                                      color: BrandColors.burgundyDark,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Icon(
                                    Icons.arrow_forward_rounded,
                                    size: 12,
                                    color: BrandColors.burgundyDark,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

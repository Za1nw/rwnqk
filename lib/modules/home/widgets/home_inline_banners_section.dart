import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/widgets/app_network_image.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_banner_item.dart';
import 'package:rwnaqk_frontend/modules/home/providers/home_providers.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/banner_navigation.dart';

/// قسم «مختارات وعروض مميزة» في الشاشة الرئيسية (موضع `home_sections`).
/// سلايدر ترويجي فاخر ببطاقة صورة كاملة وتدرج سفلي داكن وزر إجراء زجاجي
/// مع مؤشر تقدم مقسّم ومقاسات متجاوبة للهاتف والتابلت.
class HomeInlineBannersSection extends ConsumerStatefulWidget {
  final bool showHeader;
  final bool enableAutoPlay;

  const HomeInlineBannersSection({
    super.key,
    this.showHeader = true,
    this.enableAutoPlay = true,
  });

  @override
  ConsumerState<HomeInlineBannersSection> createState() =>
      _HomeInlineBannersSectionState();
}

class _HomeInlineBannersSectionState
    extends ConsumerState<HomeInlineBannersSection>
    with WidgetsBindingObserver, BannerAutoPlayMixin {
  PageController? _pageController;
  double? _lastFraction;
  int _currentPage = 0;
  int _itemCount = 0;

  @override
  PageController? get bannerPageController => _pageController;

  @override
  int get bannerItemCount => _itemCount;

  @override
  int get currentBannerIndex =>
      _itemCount == 0 ? 0 : _currentPage.clamp(0, _itemCount - 1);

  @override
  bool get isAutoPlayEnabled => widget.enableAutoPlay;

  @override
  void didUpdateWidget(covariant HomeInlineBannersSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.enableAutoPlay != widget.enableAutoPlay) {
      restartAutoPlay();
    }
  }

  PageController _ensureController(double viewportFraction, int itemCount) {
    if (_pageController != null && _lastFraction == viewportFraction) {
      return _pageController!;
    }
    _pageController?.dispose();
    _lastFraction = viewportFraction;
    final maxIndex = itemCount <= 1 ? 0 : itemCount - 1;
    _pageController = PageController(
      initialPage: _currentPage.clamp(0, maxIndex),
      viewportFraction: viewportFraction,
    );
    return _pageController!;
  }

  @override
  void dispose() {
    _pageController?.dispose();
    super.dispose();
  }

  double _viewportFractionForWidth(double width, int itemCount) {
    if (itemCount <= 1) return 1.0;
    if (width >= 960) return 0.38;
    if (width >= 600) return 0.54;
    return 0.86;
  }

  @override
  Widget build(BuildContext context) {
    final raw = ref.watch(
      homeContentProvider.select(
        (s) => s.bannersFor(BannerPlacements.homeSections),
      ),
    );
    final banners = filterValidBanners(raw);

    if (_itemCount != banners.length) {
      _itemCount = banners.length;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        restartAutoPlay();
      });
    }

    if (banners.isEmpty) {
      return const SizedBox.shrink();
    }

    final safeCurrent = _currentPage.clamp(0, banners.length - 1);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.showHeader) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Row(
              children: [
                Container(
                  width: 4,
                  height: 18,
                  decoration: BoxDecoration(
                    color: context.primary,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'مختارات وعروض مميزة',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: context.foreground,
                      fontSize: 15.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                if (banners.length > 1) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: context.primary.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      '${(safeCurrent + 1).toString().padLeft(2, '0')} / ${banners.length.toString().padLeft(2, '0')}',
                      style: TextStyle(
                        color: context.primary,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        LayoutBuilder(
          builder: (context, constraints) {
            final w = constraints.maxWidth;
            final isSingle = banners.length == 1;
            final viewportFraction = _viewportFractionForWidth(
              w,
              banners.length,
            );
            final controller = _ensureController(
              viewportFraction,
              banners.length,
            );
            final cardHeight = isSingle
                ? (w >= 600 ? 224.0 : 192.0)
                : (w >= 600 ? 208.0 : 192.0);
            final reduceMotion = MediaQuery.disableAnimationsOf(context);

            if (isSingle) {
              return Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 680),
                  child: _LuxuryInlineBannerCard(
                    banner: banners.first,
                    height: cardHeight,
                    isActive: true,
                  ),
                ),
              );
            }

            return Column(
              children: [
                SizedBox(
                  height: cardHeight,
                  child: NotificationListener<ScrollNotification>(
                    onNotification: handleBannerScrollNotification,
                    child: PageView.builder(
                      controller: controller,
                      padEnds: false,
                      clipBehavior: Clip.none,
                      physics: const BouncingScrollPhysics(),
                      itemCount: banners.length,
                      onPageChanged: (index) {
                        if (_currentPage != index) {
                          setState(() => _currentPage = index);
                        }
                        restartAutoPlay();
                      },
                    itemBuilder: (context, index) {
                      final isLast = index == banners.length - 1;
                      return AnimatedBuilder(
                        animation: controller,
                        builder: (context, child) {
                          var scale = 1.0;
                          var opacity = 1.0;
                          var translateY = 0.0;
                          var isActive = index == safeCurrent;

                          if (!reduceMotion && controller.hasClients) {
                            final position = controller.position;
                            final page = position.haveDimensions
                                ? (controller.page ??
                                      controller.initialPage.toDouble())
                                : safeCurrent.toDouble();
                            final diff = (page - index).abs().clamp(0.0, 1.0);
                            scale = 1.0 - (diff * 0.04);
                            opacity = 1.0 - (diff * 0.16);
                            translateY = diff * 5.0;
                            isActive = diff < 0.45;
                          }

                          return Padding(
                            padding: EdgeInsetsDirectional.only(
                              end: isLast ? 0 : 12,
                            ),
                            child: Transform.translate(
                              offset: Offset(0, translateY),
                              child: Transform.scale(
                                scale: scale,
                                alignment: AlignmentDirectional.centerStart,
                                child: Opacity(
                                  opacity: opacity,
                                  child: _LuxuryInlineBannerCard(
                                    banner: banners[index],
                                    height: cardHeight,
                                    isActive: isActive,
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      );
                    },
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                _SegmentedProgressIndicator(
                  count: banners.length,
                  activeIndex: safeCurrent,
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _LuxuryInlineBannerCard extends StatelessWidget {
  final HomeBannerItem banner;
  final double height;
  final bool isActive;

  const _LuxuryInlineBannerCard({
    required this.banner,
    required this.height,
    required this.isActive,
  });

  @override
  Widget build(BuildContext context) {
    final title = banner.titleKey.tr.trim();
    final subtitle = banner.subtitleKey.tr.trim();
    final badge = banner.badgeKey.tr.trim();
    final hasAction = banner.hasAction;
    final isDark = context.isDark;
    final radius = BorderRadius.circular(20);

    return SizedBox(
      width: double.infinity,
      height: height,
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: hasAction
              ? () => handleBannerTap(banner, context: context)
              : null,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(
                color: isActive
                    ? (isDark
                          ? BrandColors.gold.withValues(alpha: 0.44)
                          : context.primary.withValues(alpha: 0.28))
                    : (isDark
                          ? BrandColors.gold.withValues(alpha: 0.22)
                          : context.border.withValues(alpha: 0.75)),
                width: isActive ? 1.2 : 1.0,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(
                    alpha: isDark
                        ? (isActive ? 0.36 : 0.22)
                        : (isActive ? 0.10 : 0.05),
                  ),
                  blurRadius: isActive ? 16 : 10,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: radius,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (banner.imageUrl.trim().isNotEmpty)
                    AppNetworkImage(
                      url: banner.imageUrl,
                      fit: BoxFit.cover,
                      backgroundColor: context.muted.withValues(alpha: 0.35),
                    )
                  else
                    const BannerImagePlaceholder(),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: const [0.0, 0.48, 1.0],
                        colors: [
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.22),
                          Colors.black.withValues(alpha: 0.72),
                        ],
                      ),
                    ),
                  ),
                  if (badge.isNotEmpty)
                    PositionedDirectional(
                      top: 12,
                      start: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: BrandColors.gold,
                          borderRadius: BorderRadius.circular(999),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.22),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Text(
                          badge,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: BrandColors.lightText,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                  PositionedDirectional(
                    start: 14,
                    end: 14,
                    bottom: 14,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (title.isNotEmpty)
                                Text(
                                  title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w900,
                                    height: 1.2,
                                  ),
                                ),
                              if (subtitle.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  subtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.86),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (hasAction) ...[
                          const SizedBox(width: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.55),
                              ),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'اكتشف',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                SizedBox(width: 4),
                                Icon(
                                  Icons.arrow_forward_rounded,
                                  size: 14,
                                  color: Colors.white,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SegmentedProgressIndicator extends StatelessWidget {
  final int count;
  final int activeIndex;

  const _SegmentedProgressIndicator({
    required this.count,
    required this.activeIndex,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: List.generate(count, (index) {
        final isActive = index == activeIndex;
        return Expanded(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            margin: EdgeInsetsDirectional.only(end: index == count - 1 ? 0 : 6),
            height: isActive ? 4 : 3,
            decoration: BoxDecoration(
              color: isActive
                  ? context.primary
                  : context.border.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(99),
            ),
          ),
        );
      }),
    );
  }
}

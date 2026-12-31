import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/routing/app_nav.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/utils/app_breakpoints.dart';
import 'package:rwnaqk_frontend/core/widgets/app_network_image.dart';
import 'package:rwnaqk_frontend/core/widgets/common/app_section_header.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/product_collection_item.dart';
import 'package:rwnaqk_frontend/modules/home/providers/home_providers.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/home_layout.dart';
import 'package:rwnaqk_frontend/routes/app_routes.dart';

/// قسم «تشكيلات رونقك» في الشاشة الرئيسية:
/// يحافظ على تصميم البطاقة الفاخرة ذات الصورة الكاملة والتدرج الداكن مع ارتفاع متوازن ومدمج.
class HomeCollectionsSection extends ConsumerStatefulWidget {
  const HomeCollectionsSection({super.key});

  @override
  ConsumerState<HomeCollectionsSection> createState() =>
      _HomeCollectionsSectionState();
}

class _HomeCollectionsSectionState
    extends ConsumerState<HomeCollectionsSection> {
  static const int _maxHomeCollections = 5;

  PageController? _pageController;
  double? _lastFraction;
  int _currentPage = 0;

  PageController _ensureController(double viewportFraction) {
    if (_pageController != null && _lastFraction == viewportFraction) {
      return _pageController!;
    }
    _pageController?.dispose();
    _lastFraction = viewportFraction;
    _pageController = PageController(
      initialPage: _currentPage,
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
    if (width >= 1040) return 0.28;
    if (width >= 820) return 0.34;
    if (width >= 600) return 0.44;
    if (width >= AppBreakpoints.compact) return 0.56;
    return 0.85;
  }

  @override
  Widget build(BuildContext context) {
    final collections = ref.watch(
      homeContentProvider.select((s) => s.collections),
    );

    if (collections.isEmpty) {
      return const SizedBox.shrink();
    }

    final visibleCollections = collections.take(_maxHomeCollections).toList();

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final isSingle = visibleCollections.length == 1;
        final viewportFraction = _viewportFractionForWidth(
          w,
          visibleCollections.length,
        );
        final controller = _ensureController(viewportFraction);
        final cardWidth = isSingle ? w.clamp(0.0, 420.0) : w * viewportFraction;
        // ارتفاع متوازن وأنيق على الهواتف بدلاً من الارتفاع الكبير السابق (256-316)، مع الحفاظ على مقاسات التابلت
        final cardHeight = w >= 600
            ? (cardWidth * 0.72).clamp(256.0, 296.0)
            : (cardWidth * 0.68).clamp(198.0, 218.0);
        final safeCurrent = _currentPage.clamp(
          0,
          visibleCollections.length - 1,
        );
        final reduceMotion = MediaQuery.disableAnimationsOf(context);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppSectionHeader(
              title: Tk.homeCollectionsTitle.tr,
              actionText: Tk.homeSeeAll.tr,
              onActionTap: () => AppNav.toNamed(AppRoutes.collections),
            ),
            const SizedBox(height: HomeLayout.innerGap),
            SizedBox(
              height: cardHeight,
              child: isSingle
                  ? Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: SizedBox(
                        width: cardWidth,
                        height: cardHeight,
                        child: _HorizontalAnimatedCollectionCard(
                          item: visibleCollections.first,
                          parallaxOffset: 0.0,
                          heroTag:
                              'collection-magazine-hero-${visibleCollections.first.slug}',
                          onTap: () => AppNav.toNamed(
                            AppRoutes.collectionDetails,
                            arguments: visibleCollections.first.slug,
                          ),
                        ),
                      ),
                    )
                  : PageView.builder(
                      controller: controller,
                      padEnds: false,
                      clipBehavior: Clip.none,
                      physics: const BouncingScrollPhysics(),
                      itemCount: visibleCollections.length,
                      onPageChanged: (index) {
                        if (_currentPage != index) {
                          setState(() => _currentPage = index);
                        }
                      },
                      itemBuilder: (context, index) {
                        final item = visibleCollections[index];
                        final isLast = index == visibleCollections.length - 1;

                        return AnimatedBuilder(
                          animation: controller,
                          builder: (context, child) {
                            var scale = 1.0;
                            var opacity = 1.0;
                            var parallaxOffset = 0.0;

                            if (!reduceMotion && controller.hasClients) {
                              final position = controller.position;
                              final page = position.haveDimensions
                                  ? (controller.page ??
                                        controller.initialPage.toDouble())
                                  : _currentPage.toDouble();
                              final diff = (page - index).clamp(-1.0, 1.0);
                              final absDiff = diff.abs();
                              scale = 1.0 - (absDiff * 0.05);
                              opacity = 1.0 - (absDiff * 0.15);
                              parallaxOffset = diff * 12.0;
                            }

                            return Padding(
                              padding: EdgeInsetsDirectional.only(
                                end: isLast ? 0 : 12,
                              ),
                              child: Transform.scale(
                                scale: scale,
                                alignment: AlignmentDirectional.centerStart,
                                child: Opacity(
                                  opacity: opacity,
                                  child: _HorizontalAnimatedCollectionCard(
                                    item: item,
                                    parallaxOffset: parallaxOffset,
                                    heroTag: index == 0
                                        ? 'collection-magazine-hero-${item.slug}'
                                        : null,
                                    onTap: () => AppNav.toNamed(
                                      AppRoutes.collectionDetails,
                                      arguments: item.slug,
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
            if (visibleCollections.length > 1) ...[
              const SizedBox(height: 12),
              _CarouselDotsIndicator(
                count: visibleCollections.length,
                activeIndex: safeCurrent,
              ),
            ],
          ],
        );
      },
    );
  }
}

class _HorizontalAnimatedCollectionCard extends StatelessWidget {
  final ProductCollectionItem item;
  final double parallaxOffset;
  final String? heroTag;
  final VoidCallback onTap;

  const _HorizontalAnimatedCollectionCard({
    required this.item,
    required this.parallaxOffset,
    required this.heroTag,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final subtitle = (item.promotionalText ?? item.description)?.trim();
    final hasSubtitle = subtitle != null && subtitle.isNotEmpty;
    final countLabel = Tk.collectionsProductsCount.trParams({
      'count': '${item.productsCount}',
    });

    Widget imageLayer = Transform.translate(
      offset: Offset(parallaxOffset, 0),
      child: Transform.scale(
        scale: 1.06,
        child: item.imageUrl != null
            ? AppNetworkImage(
                url: item.imageUrl!,
                fit: BoxFit.cover,
                alignment: Alignment.center,
              )
            : const _CollectionFallbackArt(),
      ),
    );

    if (heroTag != null) {
      imageLayer = Hero(tag: heroTag!, child: imageLayer);
    }

    return Semantics(
      button: true,
      label: item.title,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Stack(
              fit: StackFit.expand,
              children: [
                imageLayer,
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: const [0.0, 0.38, 1.0],
                      colors: [
                        Colors.black.withValues(alpha: 0.14),
                        Colors.black.withValues(alpha: 0.10),
                        Colors.black.withValues(alpha: 0.80),
                      ],
                    ),
                  ),
                ),
                PositionedDirectional(
                  top: 12,
                  start: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.50),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      countLabel,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                PositionedDirectional(
                  start: 14,
                  end: 14,
                  bottom: 14,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          height: 1.22,
                        ),
                      ),
                      if (hasSubtitle) ...[
                        const SizedBox(height: 3),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.88),
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            height: 1.3,
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      IgnorePointer(
                        child: OutlinedButton(
                          onPressed: onTap,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            backgroundColor: Colors.white.withValues(
                              alpha: 0.12,
                            ),
                            side: BorderSide(
                              color: Colors.white.withValues(alpha: 0.78),
                              width: 1.0,
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 6,
                            ),
                            minimumSize: const Size(0, 32),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                          child: Text(
                            Tk.collectionsDiscoverAction.tr,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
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

class _CarouselDotsIndicator extends StatelessWidget {
  final int count;
  final int activeIndex;

  const _CarouselDotsIndicator({
    required this.count,
    required this.activeIndex,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(count, (index) {
        final isActive = index == activeIndex;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          margin: const EdgeInsets.symmetric(horizontal: 3),
          width: isActive ? 22 : 6,
          height: 6,
          decoration: BoxDecoration(
            color: isActive
                ? context.primary
                : context.border.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(999),
          ),
        );
      }),
    );
  }
}

class _CollectionFallbackArt extends StatelessWidget {
  const _CollectionFallbackArt();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: context.isDark
              ? [DarkColors.muted, DarkColors.card]
              : [
                  context.primary.withValues(alpha: 0.16),
                  context.primary.withValues(alpha: 0.05),
                ],
        ),
      ),
      alignment: Alignment.center,
      child: Icon(
        Icons.auto_awesome_outlined,
        size: 32,
        color: context.primary.withValues(alpha: 0.7),
      ),
    );
  }
}

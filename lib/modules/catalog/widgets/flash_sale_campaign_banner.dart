import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/widgets/app_network_image.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_banner_item.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/banner_navigation.dart';

/// تصميم حملة ترويجية متحركة خاص بشاشة التخفيضات السريعة (`flash_sale_screen`).
/// يستخدم PageView.builder حقيقي لتحريك السلايد بالكامل أفقياً بانسيابية،
/// مع تشغيل تلقائي متوافق مع دورة حياة التطبيق وإيقاف أثناء سحب المستخدم.
class FlashSaleCampaignBanner extends StatefulWidget {
  final List<HomeBannerItem> banners;
  final bool enableAutoPlay;

  const FlashSaleCampaignBanner({
    super.key,
    required this.banners,
    this.enableAutoPlay = true,
  });

  @override
  State<FlashSaleCampaignBanner> createState() =>
      _FlashSaleCampaignBannerState();
}

class _FlashSaleCampaignBannerState extends State<FlashSaleCampaignBanner>
    with WidgetsBindingObserver, BannerAutoPlayMixin {
  PageController? _pageController;
  int _selectedIndex = 0;

  bool get _hasMultiple => widget.banners.length > 1;

  @override
  PageController? get bannerPageController => _pageController;

  @override
  int get bannerItemCount => widget.banners.length;

  @override
  int get currentBannerIndex => _selectedIndex;

  @override
  bool get isAutoPlayEnabled => widget.enableAutoPlay;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: 0);
    restartAutoPlay();
  }

  @override
  void didUpdateWidget(covariant FlashSaleCampaignBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_selectedIndex >= widget.banners.length) {
      _selectedIndex = 0;
      if (_pageController?.hasClients == true) {
        _pageController!.jumpToPage(0);
      }
    }
    if (oldWidget.banners.length != widget.banners.length ||
        oldWidget.enableAutoPlay != widget.enableAutoPlay) {
      restartAutoPlay();
    }
  }

  @override
  void dispose() {
    _pageController?.dispose();
    super.dispose();
  }

  void _animateToIndex(int index) {
    final controller = _pageController;
    if (controller == null || !controller.hasClients) return;
    stopAutoPlay();
    controller
        .animateToPage(
          index,
          duration: autoPlayAnimationDuration,
          curve: Curves.easeInOutCubic,
        )
        .whenComplete(() {
          if (mounted) restartAutoPlay();
        });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.banners.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 184,
          child: NotificationListener<ScrollNotification>(
            onNotification: handleBannerScrollNotification,
            child: PageView.builder(
              controller: _pageController,
              itemCount: widget.banners.length,
              physics: _hasMultiple
                  ? const BouncingScrollPhysics()
                  : const NeverScrollableScrollPhysics(),
              onPageChanged: (index) {
                if (mounted) {
                  setState(() => _selectedIndex = index);
                }
                restartAutoPlay();
              },
              itemBuilder: (context, index) {
                return _CampaignSlideCard(banner: widget.banners[index]);
              },
            ),
          ),
        ),
        if (_hasMultiple) ...[
          const SizedBox(height: 10),
          SizedBox(
            height: 32,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: widget.banners.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final b = widget.banners[index];
                final isSelected = index == _selectedIndex;
                final label = b.badgeKey.tr.trim().isNotEmpty
                    ? b.badgeKey.tr.trim()
                    : b.titleKey.tr.trim();

                return InkWell(
                  borderRadius: BorderRadius.circular(99),
                  onTap: () => _animateToIndex(index),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected ? context.primary : context.card,
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(
                        color: isSelected ? context.primary : context.border,
                      ),
                    ),
                    child: Center(
                      child: Text(
                        label.isNotEmpty ? label : 'عرض ${index + 1}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: isSelected
                              ? context.primaryForeground
                              : context.foreground,
                          fontSize: 11,
                          fontWeight:
                              isSelected ? FontWeight.w800 : FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
  }
}

class _CampaignSlideCard extends StatelessWidget {
  final HomeBannerItem banner;
  const _CampaignSlideCard({required this.banner});

  @override
  Widget build(BuildContext context) {
    final title = banner.titleKey.tr.trim();
    final subtitle = banner.subtitleKey.tr.trim();
    final badge = banner.badgeKey.tr.trim();
    final hasImage = banner.imageUrl.trim().isNotEmpty;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () => handleBannerTap(banner, context: context),
        child: Container(
          width: double.infinity,
          height: 184,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            color: context.card,
            border: Border.all(
              color: context.border,
              width: 1.0,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                flex: 6,
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(
                    16,
                    14,
                    12,
                    14,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: BrandColors.burgundy,
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.bolt_rounded,
                                  size: 13,
                                  color: Colors.white,
                                ),
                                const SizedBox(width: 3),
                                Flexible(
                                  child: Text(
                                    badge.isNotEmpty
                                        ? badge
                                        : 'حملة التخفيضات',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (title.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text(
                              title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: context.foreground,
                                fontSize: 16,
                                height: 1.2,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                          if (subtitle.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              subtitle,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: context.mutedForeground,
                                fontSize: 11.5,
                                height: 1.25,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: context.primary,
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                'استكشف العرض',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: context.primaryForeground,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(
                              Icons.arrow_forward_rounded,
                              size: 13,
                              color: context.primaryForeground,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                flex: 4,
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(
                    0,
                    10,
                    10,
                    10,
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: hasImage
                        ? AppNetworkImage(
                            url: banner.imageUrl,
                            fit: BoxFit.cover,
                            backgroundColor:
                                Colors.black.withValues(alpha: 0.2),
                          )
                        : const BannerImagePlaceholder(
                            icon: Icons.bolt_rounded,
                          ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

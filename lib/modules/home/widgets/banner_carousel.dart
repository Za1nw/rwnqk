import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/widgets/app_network_image.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_banner_item.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/banner_navigation.dart';

class BannerCarousel extends StatefulWidget {
  final List<HomeBannerItem> items;
  final int index;
  final ValueChanged<int> onChanged;
  final PageController? controller;
  final bool enableAutoPlay;

  const BannerCarousel({
    super.key,
    required this.items,
    required this.index,
    required this.onChanged,
    this.controller,
    this.enableAutoPlay = true,
  });

  @override
  State<BannerCarousel> createState() => _BannerCarouselState();
}

class _BannerCarouselState extends State<BannerCarousel>
    with WidgetsBindingObserver, BannerAutoPlayMixin {
  PageController? _pageController;
  double? _lastFraction;
  bool _ownsController = false;

  @override
  PageController? get bannerPageController =>
      widget.controller ?? _pageController;

  @override
  int get bannerItemCount => widget.items.length;

  @override
  int get currentBannerIndex =>
      widget.items.isEmpty ? 0 : widget.index.clamp(0, widget.items.length - 1);

  @override
  bool get isAutoPlayEnabled => widget.enableAutoPlay;

  @override
  void initState() {
    super.initState();
    restartAutoPlay();
  }

  PageController _ensureController(double viewportFraction) {
    if (widget.controller != null) {
      return widget.controller!;
    }
    if (_pageController != null && _lastFraction == viewportFraction) {
      return _pageController!;
    }
    _pageController?.dispose();
    _ownsController = true;
    _lastFraction = viewportFraction;
    final maxIndex = widget.items.isEmpty ? 0 : widget.items.length - 1;
    _pageController = PageController(
      initialPage: widget.index.clamp(0, maxIndex),
      viewportFraction: viewportFraction,
    );
    return _pageController!;
  }

  @override
  void didUpdateWidget(covariant BannerCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);

    final controller = widget.controller ?? _pageController;
    final maxIndex = widget.items.isEmpty ? 0 : widget.items.length - 1;
    final safeIndex = widget.index.clamp(0, maxIndex);

    if (controller != null &&
        safeIndex != oldWidget.index &&
        controller.hasClients &&
        (controller.page?.round() ?? controller.initialPage) != safeIndex) {
      controller.animateToPage(
        safeIndex,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    }

    if (oldWidget.items.length != widget.items.length ||
        oldWidget.enableAutoPlay != widget.enableAutoPlay) {
      restartAutoPlay();
    }
  }

  @override
  void dispose() {
    if (_ownsController) {
      _pageController?.dispose();
    }
    super.dispose();
  }

  double _viewportFractionForWidth(double width) {
    if (widget.items.length <= 1) return 1.0;
    if (width >= 960) return 0.50;
    if (width >= 600) return 0.62;
    return 0.88;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.items.isEmpty) return const SizedBox.shrink();

    return LayoutBuilder(
      builder: (context, c) {
        final w = c.maxWidth;
        final isSingle = widget.items.length == 1;
        final viewportFraction = _viewportFractionForWidth(w);
        final controller = _ensureController(viewportFraction);
        final cardWidth = isSingle ? w.clamp(0.0, 680.0) : w * viewportFraction;
        final h = (cardWidth * 0.46).clamp(170.0, 210.0);

        Widget pageView = SizedBox(
          height: h,
          child: NotificationListener<ScrollNotification>(
            onNotification: handleBannerScrollNotification,
            child: PageView.builder(
              controller: controller,
              itemCount: widget.items.length,
              onPageChanged: (newIndex) {
                widget.onChanged(newIndex);
                restartAutoPlay();
              },
              padEnds: true,
              clipBehavior: Clip.none,
              physics: const BouncingScrollPhysics(),
              itemBuilder: (context, i) {
                return AnimatedBuilder(
                  animation: controller,
                  builder: (context, child) {
                    double diff = 0.0;
                    if (controller.hasClients &&
                        controller.position.haveDimensions) {
                      diff =
                          (controller.page ??
                              controller.initialPage.toDouble()) -
                          i;
                    } else {
                      diff = (widget.index - i).toDouble();
                    }

                    final clamped = diff.clamp(-1.0, 1.0);
                    final absDiff = clamped.abs();
                    final isRtl =
                        Directionality.of(context) == TextDirection.rtl;
                    final rtlMultiplier = isRtl ? -1.0 : 1.0;

                    final scale = (1.0 - (absDiff * 0.11)).clamp(0.87, 1.0);
                    final rotationY = clamped * -0.18 * rtlMultiplier;
                    final pullOffset = cardWidth * 0.045;
                    final translationX = clamped * pullOffset * rtlMultiplier;

                    final matrix = Matrix4.identity()
                      ..setEntry(3, 2, 0.0012)
                      ..multiply(
                        Matrix4.translationValues(translationX, 0.0, 0.0),
                      )
                      ..multiply(Matrix4.rotationY(rotationY))
                      ..multiply(Matrix4.diagonal3Values(scale, scale, 1.0));

                    final opacity = (1.0 - (absDiff * 0.24)).clamp(0.72, 1.0);

                    return Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: isSingle ? 0 : 4,
                      ),
                      child: Transform(
                        transform: matrix,
                        alignment: Alignment.center,
                        child: Opacity(opacity: opacity, child: child),
                      ),
                    );
                  },
                  child: _BannerCard(item: widget.items[i]),
                );
              },
            ),
          ),
        );

        if (isSingle && w > 680) {
          pageView = Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: pageView,
            ),
          );
        }

        return Column(
          children: [
            pageView,
            if (widget.items.length > 1) ...[
              const SizedBox(height: 12),
              _Dots(
                count: widget.items.length,
                activeIndex: widget.index.clamp(0, widget.items.length - 1),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _BannerCard extends StatelessWidget {
  final HomeBannerItem item;
  const _BannerCard({required this.item});

  void _onTap(BuildContext context) {
    handleBannerTap(item, context: context);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final radius = BorderRadius.circular(18);

    final title = item.titleKey.tr.trim();
    final subtitle = item.subtitleKey.tr.trim();
    final badge = item.badgeKey.tr.trim();
    final hasText = title.isNotEmpty || subtitle.isNotEmpty || badge.isNotEmpty;

    final hasAction = item.hasAction;

    return InkWell(
      onTap: hasAction ? () => _onTap(context) : null,
      borderRadius: radius,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 0, vertical: 4),
        decoration: BoxDecoration(
          borderRadius: radius,
          border: Border.all(
            color: isDark
                ? DarkColors.border
                : BrandColors.burgundy.withValues(alpha: 0.14),
            width: 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: isDark
                  ? Colors.black.withValues(alpha: 0.45)
                  : BrandColors.burgundy.withValues(alpha: 0.10),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // 1. صورة الخلفية أو تدرج ألوان بديل
              if (item.imageUrl.isNotEmpty)
                AppNetworkImage(
                  url: item.imageUrl,
                  fit: BoxFit.cover,
                  width: double.infinity,
                  height: double.infinity,
                  filterQuality: FilterQuality.high,
                  loadingWidget: Container(
                    color: isDark ? DarkColors.card : const Color(0xFFFFF0F5),
                    alignment: Alignment.center,
                    child: SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          isDark ? DarkColors.primary : BrandColors.burgundy,
                        ),
                      ),
                    ),
                  ),
                )
              else
                _buildFallbackBackground(isDark),

              // 2. تدرج لوني جانبي متوازن يضمن وضوح النص ويترك مساحة الصورة المقابلة مشرقة
              if (hasText)
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: isRtl
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        end: isRtl
                            ? Alignment.centerLeft
                            : Alignment.centerRight,
                        colors: [
                          (isDark ? Colors.black : const Color(0xFF220010))
                              .withValues(alpha: 0.68),
                          (isDark ? Colors.black : const Color(0xFF220010))
                              .withValues(alpha: 0.34),
                          Colors.transparent,
                        ],
                        stops: const [0.0, 0.44, 0.76],
                      ),
                    ),
                  ),
                ),

              // 3. النصوص والشارة الترويجية وزر الإجراء بتباعد متوازن غير متزاحم
              if (hasText)
                Positioned.fill(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (badge.isNotEmpty) ...[
                              _Badge(text: badge),
                              const SizedBox(height: 7),
                            ],
                            if (title.isNotEmpty)
                              ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 196,
                                ),
                                child: Text(
                                  title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 16.5,
                                    fontFamily: 'Cairo',
                                    height: 1.22,
                                    shadows: [
                                      Shadow(
                                        color: Colors.black87,
                                        blurRadius: 6,
                                        offset: Offset(0, 1),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            if (subtitle.isNotEmpty) ...[
                              const SizedBox(height: 5),
                              ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 188,
                                ),
                                child: Text(
                                  subtitle,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.92),
                                    fontWeight: FontWeight.w600,
                                    fontSize: 11.5,
                                    fontFamily: 'Cairo',
                                    height: 1.26,
                                    shadows: const [
                                      Shadow(
                                        color: Colors.black54,
                                        blurRadius: 4,
                                        offset: Offset(0, 1),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                            if (hasAction) ...[
                              const SizedBox(height: 10),
                              _CtaButton(isDark: isDark),
                            ],
                          ],
                        ),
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

  Widget _buildFallbackBackground(bool isDark) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const [DarkColors.muted, DarkColors.card, DarkColors.background]
              : const [Color(0xFFFFF1F6), Color(0xFFFDE4ED), Color(0xFFF9D1E0)],
        ),
      ),
    );
  }
}

class _CtaButton extends StatelessWidget {
  final bool isDark;
  const _CtaButton({required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5.5),
      decoration: BoxDecoration(
        color: context.accent,
        borderRadius: BorderRadius.circular(8),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.22),
            blurRadius: 5,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'تسوق الآن',
            style: TextStyle(
              color: context.accentForeground,
              fontWeight: FontWeight.w800,
              fontSize: 11,
              fontFamily: 'Cairo',
              height: 1.1,
            ),
          ),
          const SizedBox(width: 4),
          Icon(
            Icons.arrow_forward_rounded,
            size: 12,
            color: context.accentForeground,
          ),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  final String text;
  const _Badge({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: context.accent,
        borderRadius: BorderRadius.circular(6),
        boxShadow: [
          BoxShadow(
            color: context.isDark
                ? Colors.transparent
                : BrandColors.gold.withValues(alpha: 0.35),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Color(0xFF26141E),
          fontWeight: FontWeight.w900,
          fontSize: 10,
          fontFamily: 'Cairo',
          height: 1.05,
        ),
      ),
    );
  }
}

class _Dots extends StatelessWidget {
  final int count;
  final int activeIndex;
  const _Dots({required this.count, required this.activeIndex});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'carousel_dots',
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: List.generate(count, (i) {
          final active = i == activeIndex;

          return AnimatedContainer(
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
            margin: const EdgeInsets.symmetric(horizontal: 3),
            width: active ? 22 : 6,
            height: 6,
            decoration: BoxDecoration(
              color: active
                  ? context.primary
                  : context.border.withValues(alpha: 0.65),
              borderRadius: BorderRadius.circular(999),
            ),
          );
        }),
      ),
    );
  }
}

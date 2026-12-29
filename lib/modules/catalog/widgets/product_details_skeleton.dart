import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/home_skeletons.dart';

/// هيكل تحميل متكامل لشاشة تفاصيل المنتج يطابق التصميم الجديد على الهواتف والشاشات الكبيرة
class ProductDetailsSkeleton extends StatelessWidget {
  final int crossAxisCount;
  final bool hasVariations;
  final bool hasSizeGuide;

  const ProductDetailsSkeleton({
    super.key,
    this.crossAxisCount = 2,
    this.hasVariations = false,
    this.hasSizeGuide = false,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxW = constraints.maxWidth;
        final isWideLayout = maxW >= 860;
        final isSplitHeader = maxW >= 720;
        final padH = maxW >= 900
            ? 28.0
            : maxW >= 600
            ? 20.0
            : 12.0;
        final topInset = isSplitHeader
            ? MediaQuery.of(context).padding.top + kToolbarHeight + 8
            : 0.0;

        final headerSkeleton = _HeaderCardSkeleton(
          isSplit: isSplitHeader,
          contentHorizontalPadding: isSplitHeader ? 4 : padH,
          hasVariations: hasVariations,
          hasSizeGuide: hasSizeGuide,
        );

        final specsSkeleton = const _SpecificationsCardSkeleton();
        final reviewsSkeleton = const _ReviewsSectionSkeleton();

        return AppShimmer(
          child: SingleChildScrollView(
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              isSplitHeader ? padH : 0,
              topInset,
              isSplitHeader ? padH : 0,
              28,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1180),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 1. Header (معرض الصور + البيانات الأساسية + الخصائص والكمية)
                    headerSkeleton,

                    const SizedBox(height: 18),

                    Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: isSplitHeader ? 0 : padH,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // 2 & 3. Specifications + Reviews (جنباً إلى جنب على الشاشات الكبيرة)
                          if (isWideLayout)
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(flex: 5, child: specsSkeleton),
                                const SizedBox(width: 18),
                                Expanded(flex: 6, child: reviewsSkeleton),
                              ],
                            )
                          else ...[
                            specsSkeleton,
                            const SizedBox(height: 18),
                            reviewsSkeleton,
                          ],

                          const SizedBox(height: 18),

                          // 4. قسم المنتجات الموصى بها
                          _RecommendedSectionSkeleton(
                            crossAxisCount: crossAxisCount,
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
      },
    );
  }
}

/// هيكل شريط الإجراءات السفلي (المفضلة، أضف للسلة، اشتري الآن)
class ProductDetailsBottomBarSkeleton extends StatelessWidget {
  const ProductDetailsBottomBarSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return AppShimmer(
      child: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final w = constraints.maxWidth;
            final padH = w > 760 ? (w - 760) / 2 + 16.0 : 14.0;
            return Container(
              height: 72,
              padding: EdgeInsets.symmetric(horizontal: padH, vertical: 11),
              decoration: BoxDecoration(
                color: context.background,
                border: Border(
                  top: BorderSide(
                    color: context.border.withValues(alpha: 0.65),
                    width: 0.8,
                  ),
                ),
              ),
              child: const Row(
                children: [
                  SkeletonBox(width: 48, height: 48, borderRadius: 14),
                  SizedBox(width: 10),
                  Expanded(
                    flex: 5,
                    child: SkeletonBox(height: 48, borderRadius: 14),
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    flex: 5,
                    child: SkeletonBox(height: 48, borderRadius: 14),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

// ==============================================================================
// INTERNAL SECTION SKELETONS
// ==============================================================================

class _HeaderCardSkeleton extends StatelessWidget {
  final bool isSplit;
  final double contentHorizontalPadding;
  final bool hasVariations;
  final bool hasSizeGuide;

  const _HeaderCardSkeleton({
    required this.isSplit,
    required this.contentHorizontalPadding,
    this.hasVariations = false,
    this.hasSizeGuide = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gallerySurface = isDark
        ? const Color(0xFF1C1F23)
        : const Color(0xFFF3EDF1);
    final surfaceTint = isDark ? context.card : const Color(0xFFFAF5F8);
    final topSafePadding = isSplit
        ? 14.0
        : MediaQuery.of(context).padding.top + kToolbarHeight + 10;

    final galleryContent = AspectRatio(
      aspectRatio: 3 / 4,
      child: Stack(
        fit: StackFit.expand,
        children: [
          SkeletonBox(borderRadius: 0, color: gallerySurface),
          // Floating vertical thumbnail strip skeleton (3 rounded squares)
          PositionedDirectional(
            top: topSafePadding,
            end: 12,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: List.generate(
                3,
                (i) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: SkeletonBox(
                    width: 48,
                    height: 48,
                    borderRadius: 12,
                    color: isDark
                        ? const Color(0xFF2B3036)
                        : Colors.white.withValues(alpha: 0.72),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );

    final gallerySkeleton = isSplit
        ? ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 540),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: galleryContent,
            ),
          )
        : ClipPath(
            clipper: const _SkeletonHeroWaveClipper(),
            child: galleryContent,
          );

    final infoSkeleton = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Brand pill + Availability pill on opposite ends
        const Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            SkeletonBox.pill(width: 68, height: 22),
            SkeletonBox.pill(width: 64, height: 22),
          ],
        ),
        const SizedBox(height: 12),

        // 2. Title (2 crisp lines matching reduced ~20% scale)
        const SkeletonBox.pill(width: double.infinity, height: 15),
        const SizedBox(height: 7),
        const SkeletonBox.pill(width: 210, height: 15),
        const SizedBox(height: 10),

        // 3. Rating & reviews pill
        const SkeletonBox.pill(width: 108, height: 22),

        const SizedBox(height: 14),
        Divider(
          height: 1,
          thickness: 0.7,
          color: context.border.withValues(alpha: 0.5),
        ),
        const SizedBox(height: 12),

        // 4. Soft tinted Price & Discount strip
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            color: surfaceTint,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isDark
                  ? context.border.withValues(alpha: 0.55)
                  : context.primary.withValues(alpha: 0.08),
              width: 0.8,
            ),
          ),
          child: const Row(
            children: [
              SkeletonBox.pill(width: 96, height: 20),
              SizedBox(width: 10),
              SkeletonBox.pill(width: 56, height: 13),
              Spacer(),
              SkeletonBox(width: 56, height: 24, borderRadius: 10),
            ],
          ),
        ),

        const SizedBox(height: 14),

        // 5. Short description block with subtle vertical accent
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: isDark
                ? context.card.withValues(alpha: 0.55)
                : const Color(0xFFFCFAFB),
            borderRadius: BorderRadius.circular(12),
            border: BorderDirectional(
              start: BorderSide(
                color: context.primary.withValues(alpha: 0.35),
                width: 2.5,
              ),
            ),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SkeletonBox.pill(width: double.infinity, height: 12),
              SizedBox(height: 6),
              SkeletonBox.pill(width: 190, height: 12),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // 6. Attributes card (only when hasVariations)
        if (hasVariations) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: context.card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: context.border.withValues(alpha: 0.6),
                width: 0.8,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    SkeletonBox.circle(size: 28),
                    SizedBox(width: 8),
                    SkeletonBox.pill(width: 60, height: 14),
                    Spacer(),
                    SkeletonBox.pill(width: 64, height: 22),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: List.generate(
                    4,
                    (i) => const Padding(
                      padding: EdgeInsetsDirectional.only(end: 8),
                      child: SkeletonBox(
                        width: 48,
                        height: 34,
                        borderRadius: 10,
                      ),
                    ),
                  ),
                ),
                if (hasSizeGuide) ...[
                  const SizedBox(height: 10),
                  const SkeletonBox.pill(width: 90, height: 20),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],

        // 7. Quantity stepper & total strip
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            color: surfaceTint,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isDark
                  ? context.border.withValues(alpha: 0.55)
                  : context.primary.withValues(alpha: 0.08),
              width: 0.8,
            ),
          ),
          child: const Row(
            children: [
              SkeletonBox.pill(width: 44, height: 14),
              SizedBox(width: 10),
              SkeletonBox.pill(width: 98, height: 34),
              Spacer(),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  SkeletonBox.pill(width: 40, height: 10),
                  SizedBox(height: 4),
                  SkeletonBox.pill(width: 78, height: 17),
                ],
              ),
            ],
          ),
        ),
      ],
    );

    if (isSplit) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: 5, child: gallerySkeleton),
          const SizedBox(width: 28),
          Expanded(
            flex: 6,
            child: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: infoSkeleton,
            ),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        gallerySkeleton,
        Padding(
          padding: EdgeInsets.symmetric(horizontal: contentHorizontalPadding),
          child: infoSkeleton,
        ),
      ],
    );
  }
}

class _SkeletonHeroWaveClipper extends CustomClipper<Path> {
  const _SkeletonHeroWaveClipper();

  @override
  Path getClip(Size size) {
    final w = size.width;
    final h = size.height;
    return Path()
      ..lineTo(0, h)
      ..cubicTo(w * 0.18, h - 36, w * 0.56, h - 22, w, h - 62)
      ..lineTo(w, 0)
      ..close();
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

/// كرت المواصفات والتفاصيل المطابق لـ ProductSpecificationsCard
class _SpecificationsCardSkeleton extends StatelessWidget {
  const _SpecificationsCardSkeleton();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.border.withValues(alpha: 0.45)),
      ),
      clipBehavior: Clip.antiAlias,
      child: const Padding(
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                SkeletonBox(width: 34, height: 34, borderRadius: 10),
                SizedBox(width: 12),
                SkeletonBox.pill(width: 130, height: 16),
                Spacer(),
                SkeletonBox.circle(size: 20),
              ],
            ),
            SizedBox(height: 14),
            SkeletonBox.pill(width: double.infinity, height: 12),
            SizedBox(height: 8),
            SkeletonBox.pill(width: double.infinity, height: 12),
            SizedBox(height: 8),
            SkeletonBox.pill(width: 200, height: 12),
          ],
        ),
      ),
    );
  }
}

/// قسم المراجعات والتقييمات المطابق لـ ProductReviewsSection
class _ReviewsSectionSkeleton extends StatelessWidget {
  const _ReviewsSectionSkeleton();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            SkeletonBox.pill(width: 90, height: 16),
            SizedBox(width: 8),
            SkeletonBox.pill(width: 45, height: 14),
            Spacer(),
            SkeletonBox.pill(width: 85, height: 28),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: context.card,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: context.border.withValues(alpha: 0.45)),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  SkeletonBox.circle(size: 36),
                  SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SkeletonBox.pill(width: 80, height: 13),
                      SizedBox(height: 4),
                      SkeletonBox.pill(width: 60, height: 10),
                    ],
                  ),
                  Spacer(),
                  SkeletonBox.pill(width: 55, height: 12),
                ],
              ),
              SizedBox(height: 10),
              SkeletonBox.pill(width: double.infinity, height: 12),
              SizedBox(height: 4),
              SkeletonBox.pill(width: 180, height: 12),
            ],
          ),
        ),
      ],
    );
  }
}

/// قسم المنتجات الموصى بها (لك خصيصاً)
class _RecommendedSectionSkeleton extends StatelessWidget {
  final int crossAxisCount;

  const _RecommendedSectionSkeleton({required this.crossAxisCount});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 4,
              height: 18,
              decoration: BoxDecoration(
                color: context.primary,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(width: 8),
            const SkeletonBox.pill(width: 90, height: 16),
          ],
        ),
        const SizedBox(height: 12),
        HomeProductGridSkeleton(crossAxisCount: crossAxisCount),
      ],
    );
  }
}

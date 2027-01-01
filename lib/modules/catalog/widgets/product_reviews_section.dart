import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/product_review.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/add_review_sheet.dart';

class ProductReviewsSection extends StatelessWidget {
  final String? title;
  final List<ProductReview> reviews;
  final VoidCallback? onViewAll;
  final VoidCallback? onGoToOrders;
  final String? viewAllText;
  final bool previewOnly;
  final Function(double rating, String comment, String name)? onAddReview;

  const ProductReviewsSection({
    super.key,
    this.title,
    required this.reviews,
    this.onViewAll,
    this.onGoToOrders,
    this.viewAllText,
    this.previewOnly = true,
    this.onAddReview,
  });

  double get averageRating {
    if (reviews.isEmpty) return 0;
    final total = reviews.fold<double>(0, (sum, r) => sum + r.rating);
    return total / reviews.length;
  }

  void _openAddReview(BuildContext context) {
    AddReviewSheet.show(
      context,
      onSubmit: (rating, comment, name) {
        onAddReview?.call(rating, comment, name);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final resolvedTitle = title ?? Tk.reviewsSectionTitle.tr;

    if (reviews.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionTitle(
            title: resolvedTitle,
            count: 0,
            rating: null,
            onAddTap: onAddReview != null
                ? () => _openAddReview(context)
                : null,
          ),
          const SizedBox(height: 12),
          _EmptyReviews(
            onAddTap: onAddReview != null
                ? () => _openAddReview(context)
                : null,
          ),
          const SizedBox(height: 12),
          _HowToReviewGuide(onGoToOrders: onGoToOrders),
        ],
      );
    }

    final items = previewOnly ? reviews.take(3).toList() : reviews;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionTitle(
          title: resolvedTitle,
          count: reviews.length,
          rating: averageRating,
          onAddTap: onAddReview != null ? () => _openAddReview(context) : null,
        ),
        const SizedBox(height: 12),
        _ReviewsSummaryBlock(reviews: reviews, averageRating: averageRating),
        const SizedBox(height: 14),
        for (int i = 0; i < items.length; i++) ...[
          if (i > 0)
            Divider(
              height: 20,
              thickness: 0.7,
              color: context.border.withValues(alpha: 0.45),
            ),
          _ReviewItem(review: items[i]),
        ],
        if (onAddReview != null || onViewAll != null) ...[
          const SizedBox(height: 14),
          Row(
            children: [
              if (onAddReview != null)
                Expanded(
                  child: SizedBox(
                    height: 44,
                    child: OutlinedButton.icon(
                      onPressed: () => _openAddReview(context),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(
                          color: context.primary.withValues(alpha: 0.35),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: Icon(
                        Icons.rate_review_outlined,
                        size: 16,
                        color: context.primary,
                      ),
                      label: Text(
                        'أضف تقييمك',
                        style: TextStyle(
                          color: context.primary,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),
                ),
              if (onAddReview != null && onViewAll != null)
                const SizedBox(width: 10),
              if (onViewAll != null)
                Expanded(
                  child: SizedBox(
                    height: 44,
                    child: OutlinedButton(
                      onPressed: onViewAll,
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(
                          color: context.border.withValues(alpha: 0.7),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(
                        viewAllText ??
                            '${Tk.reviewsViewAll.tr} (${reviews.length})',
                        style: TextStyle(
                          color: context.foreground,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
        const SizedBox(height: 12),
        _HowToReviewGuide(onGoToOrders: onGoToOrders),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;
  final int count;
  final double? rating;
  final VoidCallback? onAddTap;

  const _SectionTitle({
    required this.title,
    this.count = 0,
    this.rating,
    this.onAddTap,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Row(
            children: [
              Flexible(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 18.5,
                    fontWeight: FontWeight.w700,
                    color: context.foreground,
                    height: 1.25,
                  ),
                ),
              ),
              if (count > 0 && rating != null) ...[
                const SizedBox(width: 8),
                Text(
                  '($count)',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: context.mutedForeground,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ],
          ),
        ),
        if (onAddTap != null)
          InkWell(
            onTap: onAddTap,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: Text(
                'كتابة مراجعة',
                style: TextStyle(
                  color: context.primary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _ReviewsSummaryBlock extends StatelessWidget {
  final List<ProductReview> reviews;
  final double averageRating;

  const _ReviewsSummaryBlock({
    required this.reviews,
    required this.averageRating,
  });

  @override
  Widget build(BuildContext context) {
    final total = reviews.length;
    final counts = <int, int>{5: 0, 4: 0, 3: 0, 2: 0, 1: 0};
    for (final r in reviews) {
      final bucket = r.rating.round().clamp(1, 5);
      counts[bucket] = (counts[bucket] ?? 0) + 1;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                averageRating.toStringAsFixed(1),
                style: TextStyle(
                  color: context.foreground,
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  height: 1.0,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 4),
              _StarsRow(rating: averageRating, size: 15),
              const SizedBox(height: 3),
              Text(
                Tk.reviewsCount.trParams({'count': '$total'}),
                style: TextStyle(
                  color: context.mutedForeground,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              children: [
                for (int star = 5; star >= 1; star--)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 12,
                          child: Text(
                            '$star',
                            style: TextStyle(
                              color: context.mutedForeground,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: LinearProgressIndicator(
                              value: total > 0
                                  ? (counts[star] ?? 0) / total
                                  : 0,
                              minHeight: 5,
                              backgroundColor: context.border.withValues(
                                alpha: 0.45,
                              ),
                              valueColor: const AlwaysStoppedAnimation<Color>(
                                Colors.amber,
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
        ],
      ),
    );
  }
}

class _EmptyReviews extends StatelessWidget {
  final VoidCallback? onAddTap;

  const _EmptyReviews({this.onAddTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      decoration: BoxDecoration(
        color: Color.lerp(
          context.background,
          context.foreground,
          context.isDark ? 0.06 : 0.025,
        ),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Icon(
            Icons.rate_review_outlined,
            size: 28,
            color: context.mutedForeground.withValues(alpha: 0.8),
          ),
          const SizedBox(height: 8),
          Text(
            'لا توجد مراجعات بعد',
            style: TextStyle(
              color: context.foreground,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'كن أول من يشارك تجربته مع هذا المنتج بعد شرائه',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: context.mutedForeground,
              fontSize: 12.5,
              fontWeight: FontWeight.w400,
              height: 1.45,
            ),
          ),
          if (onAddTap != null) ...[
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: onAddTap,
              style: ElevatedButton.styleFrom(
                backgroundColor: context.primary,
                foregroundColor: context.primaryForeground,
                elevation: 0,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text(
                'كن أول من يقيّم هذا المنتج',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _HowToReviewGuide extends StatelessWidget {
  final VoidCallback? onGoToOrders;

  const _HowToReviewGuide({this.onGoToOrders});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Color.lerp(
          context.background,
          context.foreground,
          context.isDark ? 0.05 : 0.028,
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: context.border.withValues(alpha: 0.45),
          width: 0.7,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.verified_user_outlined,
            size: 19,
            color: context.primary.withValues(alpha: 0.85),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'كيف أقيّم المنتج؟',
                  style: TextStyle(
                    color: context.foreground,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'يمكنك تقييم المنتج بعد شرائه من رونقك، من خلال الانتقال إلى طلباتي واختيار الطلب والمنتج ثم إضافة تقييمك ومشاركة تجربتك.',
                  style: TextStyle(
                    color: context.mutedForeground,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w400,
                    height: 1.5,
                  ),
                ),
                if (onGoToOrders != null) ...[
                  const SizedBox(height: 6),
                  InkWell(
                    onTap: onGoToOrders,
                    borderRadius: BorderRadius.circular(6),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'انتقل إلى طلباتي',
                            style: TextStyle(
                              color: context.primary,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(width: 3),
                          Icon(
                            Directionality.of(context) == TextDirection.rtl
                                ? Icons.arrow_back_rounded
                                : Icons.arrow_forward_rounded,
                            size: 14,
                            color: context.primary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ReviewItem extends StatelessWidget {
  final ProductReview review;

  const _ReviewItem({required this.review});

  @override
  Widget build(BuildContext context) {
    final trimmedDate = (review.dateText ?? '').trim();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            CircleAvatar(
              radius: 16,
              backgroundColor: context.primary.withValues(alpha: 0.10),
              foregroundColor: context.primary,
              child: Text(
                review.name.isNotEmpty
                    ? review.name.characters.first.toUpperCase()
                    : '?',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 12.5,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    review.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13.5,
                      color: context.foreground,
                    ),
                  ),
                  if (trimmedDate.isNotEmpty) ...[
                    const SizedBox(height: 1),
                    Text(
                      trimmedDate,
                      style: TextStyle(
                        color: context.mutedForeground,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            _StarsRow(rating: review.rating),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          review.text.tr,
          style: TextStyle(
            color: context.foreground.withValues(alpha: 0.80),
            height: 1.55,
            fontSize: 13.5,
            fontWeight: FontWeight.w400,
          ),
        ),
      ],
    );
  }
}

class _StarsRow extends StatelessWidget {
  final double rating;
  final double size;

  const _StarsRow({required this.rating, this.size = 15});

  @override
  Widget build(BuildContext context) {
    final full = rating.floor().clamp(0, 5);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (i) {
        final filled = i < full;
        return Icon(
          Icons.star_rounded,
          size: size,
          color: filled ? Colors.amber : context.border.withValues(alpha: 0.5),
        );
      }),
    );
  }
}

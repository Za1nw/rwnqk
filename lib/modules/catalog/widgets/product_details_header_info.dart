import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';

class ProductDetailsHeaderInfo extends StatelessWidget {
  final String title;
  final String? shortDescription;
  final String description;
  final String? brand;

  final String priceText;
  final String? oldPriceText;
  final String? discountText;
  final Widget? timerWidget;

  final double? rating;
  final int? reviewsCount;
  final String? infoText;

  final double titleSize;
  final double priceSize;
  final double descSize;
  final double rowGap;
  final bool isWide;

  final VoidCallback? onShare;

  const ProductDetailsHeaderInfo({
    super.key,
    required this.title,
    this.shortDescription,
    required this.description,
    this.brand,
    required this.priceText,
    this.oldPriceText,
    this.discountText,
    this.timerWidget,
    this.rating,
    this.reviewsCount,
    this.infoText,
    required this.titleSize,
    required this.priceSize,
    required this.descSize,
    required this.rowGap,
    required this.isWide,
    this.onShare,
  });

  bool get _hasDiscount =>
      (oldPriceText != null && oldPriceText!.trim().isNotEmpty) &&
      (discountText != null && discountText!.trim().isNotEmpty);

  bool get _hasRating => rating != null || reviewsCount != null;

  bool get _hasStatus => (infoText ?? '').trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final trimmedBrand = (brand ?? '').trim();
    final trimmedShortDesc = (shortDescription ?? '').trim();
    final surfaceTint = context.isDark ? context.card : const Color(0xFFFAF5F8);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Clean eyebrow row: Brand text badge (no icon) + Availability pill pinned to opposite ends
        if (trimmedBrand.isNotEmpty || _hasStatus) ...[
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 6,
              children: [
                if (trimmedBrand.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4.5,
                    ),
                    decoration: BoxDecoration(
                      color: context.primary.withValues(
                        alpha: context.isDark ? 0.14 : 0.07,
                      ),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      trimmedBrand,
                      style: TextStyle(
                        color: context.primary,
                        fontWeight: FontWeight.w800,
                        fontSize: 11.5,
                        letterSpacing: 0.25,
                        height: 1.0,
                      ),
                    ),
                  ),
                if (_hasStatus) _AvailabilityPill(text: infoText!.trim()),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],

        // 2. Product Title (reduced ~20%, never truncated)
        Text(
          title,
          style: TextStyle(
            color: context.foreground,
            fontWeight: FontWeight.w800,
            fontSize: titleSize,
            height: 1.38,
          ),
        ),

        // 3. Compact Rating & Reviews pill
        if (_hasRating) ...[
          const SizedBox(height: 9),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
            decoration: BoxDecoration(
              color: Colors.amber.withValues(
                alpha: context.isDark ? 0.14 : 0.11,
              ),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (rating != null) ...[
                  const Icon(Icons.star_rounded, color: Colors.amber, size: 15),
                  const SizedBox(width: 3.5),
                  Text(
                    rating!.toStringAsFixed(1),
                    style: TextStyle(
                      color: context.foreground,
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                      height: 1.0,
                    ),
                  ),
                ],
                if (rating != null && reviewsCount != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Container(
                      width: 3,
                      height: 3,
                      decoration: BoxDecoration(
                        color: context.mutedForeground.withValues(alpha: 0.45),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                if (reviewsCount != null)
                  Text(
                    Tk.reviewsCount.trParams({'count': '$reviewsCount'}),
                    style: TextStyle(
                      color: context.mutedForeground,
                      fontWeight: FontWeight.w700,
                      fontSize: 11,
                      height: 1.0,
                    ),
                  ),
              ],
            ),
          ),
        ],

        const SizedBox(height: 14),

        // Hairline divider separating identity from pricing
        Divider(
          height: 1,
          thickness: 0.7,
          color: context.border.withValues(alpha: 0.55),
        ),

        const SizedBox(height: 12),

        // 4. Refined Price & Discount bar (reduced ~20%, crisp single-line rhythm)
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            color: surfaceTint,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: context.isDark
                  ? context.border.withValues(alpha: 0.55)
                  : context.primary.withValues(alpha: 0.08),
              width: 0.8,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 9,
                  runSpacing: 4,
                  children: [
                    Text(
                      priceText,
                      style: TextStyle(
                        color: context.primary,
                        fontWeight: FontWeight.w900,
                        fontSize: priceSize,
                        height: 1.05,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    if (_hasDiscount)
                      Text(
                        oldPriceText!,
                        style: TextStyle(
                          color: context.mutedForeground,
                          fontWeight: FontWeight.w600,
                          fontSize: 12.5,
                          decoration: TextDecoration.lineThrough,
                          decorationThickness: 1.4,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                  ],
                ),
              ),
              if (_hasDiscount) ...[
                const SizedBox(width: 8),
                _DiscountBadge(text: discountText!),
              ],
              if (timerWidget != null) ...[
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 150),
                  child: timerWidget!,
                ),
              ],
            ],
          ),
        ),

        // 5. Short Description with refined editorial vertical accent
        if (trimmedShortDesc.isNotEmpty) ...[
          SizedBox(height: rowGap + 4),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: context.isDark
                  ? context.card.withValues(alpha: 0.55)
                  : const Color(0xFFFCFAFB),
              borderRadius: BorderRadius.circular(12),
              border: BorderDirectional(
                start: BorderSide(
                  color: context.primary.withValues(alpha: 0.45),
                  width: 2.5,
                ),
              ),
            ),
            child: Text(
              trimmedShortDesc,
              style: TextStyle(
                color: context.foreground.withValues(alpha: 0.80),
                fontWeight: FontWeight.w500,
                fontSize: descSize,
                height: 1.58,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _AvailabilityPill extends StatelessWidget {
  final String text;

  const _AvailabilityPill({required this.text});

  @override
  Widget build(BuildContext context) {
    final isOutOfStock =
        text.contains('غير متوفر') ||
        text.toLowerCase().contains('out of stock');
    final statusColor = isOutOfStock ? context.destructive : context.success;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
      decoration: BoxDecoration(
        color: statusColor.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: statusColor.withValues(alpha: 0.18),
          width: 0.6,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: statusColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 5.5),
          Text(
            text,
            style: TextStyle(
              color: statusColor,
              fontWeight: FontWeight.w700,
              fontSize: 11,
              height: 1.0,
            ),
          ),
        ],
      ),
    );
  }
}

class _DiscountBadge extends StatelessWidget {
  final String text;

  const _DiscountBadge({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        gradient: BrandGradients.royalBurgundy,
        borderRadius: BorderRadius.circular(10),
        boxShadow: [
          BoxShadow(
            color: BrandColors.burgundy.withValues(alpha: 0.22),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w800,
          fontSize: 11.5,
          height: 1.0,
        ),
      ),
    );
  }
}

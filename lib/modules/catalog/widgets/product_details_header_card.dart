import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/product_attribute_group.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/product_attribute_selector.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/product_details_header_gallery.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/product_details_header_info.dart';

class ProductDetailsHeaderCard extends StatelessWidget {
  final List<String> images;
  final int? selectedImageIndex;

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

  final bool isFavorite;
  final VoidCallback? onFavorite;

  // الخصائص والمتغيرات
  final bool hasVariations;
  final List<String> selectedChips;
  final VoidCallback? onOpenVariantsSheet;
  final VoidCallback? onArrowTap;
  final bool hasSizeGuide;
  final VoidCallback? onSizeGuideTap;

  // الكمية والمجموع الإجمالي المباشر
  final int quantity;
  final int minQuantity;
  final int? maxQuantity;
  final String? purchaseLimitText;
  final VoidCallback? onIncrementQuantity;
  final VoidCallback? onDecrementQuantity;
  final String? totalPriceText;

  // الخصائص التفاعلية
  final List<ProductAttributeGroup> attributeGroups;
  final Map<String, String> selectedAttributes;
  final void Function(String groupId, String optionId)? onSelectAttribute;
  final bool Function(String groupId, String optionId)? isOptionCompatible;
  final bool Function(String groupId, String optionId)? isOptionInStock;
  final VoidCallback? onShare;
  final bool fullBleedGallery;
  final double contentHorizontalPadding;

  const ProductDetailsHeaderCard({
    super.key,
    required this.images,
    this.selectedImageIndex,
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
    this.isFavorite = false,
    this.onFavorite,
    this.hasVariations = false,
    this.selectedChips = const [],
    this.onOpenVariantsSheet,
    this.onArrowTap,
    this.hasSizeGuide = false,
    this.onSizeGuideTap,
    this.quantity = 1,
    this.minQuantity = 1,
    this.maxQuantity,
    this.purchaseLimitText,
    this.onIncrementQuantity,
    this.onDecrementQuantity,
    this.totalPriceText,
    this.attributeGroups = const [],
    this.selectedAttributes = const {},
    this.onSelectAttribute,
    this.isOptionCompatible,
    this.isOptionInStock,
    this.onShare,
    this.fullBleedGallery = false,
    this.contentHorizontalPadding = 4,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final w = c.maxWidth;
        final isCompact = w < 360;
        final isSplit = w >= 720;
        final isWide = w > 520;

        final radius = 16.0;
        final titleSize = isCompact ? 14.5 : (isWide ? 18.0 : 16.0);
        final priceSize = isCompact ? 17.5 : (isWide ? 22.0 : 19.5);
        final descSize = isCompact ? 12.5 : 13.0;
        final rowGap = isCompact ? 8.0 : 10.0;

        final gallery = ProductDetailsHeaderGallery(
          images: images,
          selectedIndex: selectedImageIndex,
          radius: radius,
          borderRadius: (fullBleedGallery && !isSplit)
              ? BorderRadius.zero
              : BorderRadius.circular(radius),
          isFavorite: isFavorite,
          onFavorite: onFavorite,
          discountText: discountText,
          heightScale: 1.0,
          useWaveBottom: fullBleedGallery && !isSplit,
          horizontalPaddingBelowGallery: (fullBleedGallery && !isSplit)
              ? contentHorizontalPadding
              : 0,
        );

        final infoSection = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ProductDetailsHeaderInfo(
              title: title,
              shortDescription: shortDescription,
              description: description,
              brand: brand,
              priceText: priceText,
              oldPriceText: oldPriceText,
              discountText: discountText,
              timerWidget: timerWidget,
              rating: rating,
              reviewsCount: reviewsCount,
              infoText: infoText,
              titleSize: titleSize,
              priceSize: priceSize,
              descSize: descSize,
              rowGap: rowGap,
              isWide: isWide,
              onShare: onShare,
            ),

            const SizedBox(height: 16),

            // Modern cohesive selection & quantity zone
            _ProductSelectionAndQuantitySection(
              hasVariations: hasVariations,
              selectedChips: selectedChips,
              quantity: quantity,
              minQuantity: minQuantity,
              maxQuantity: maxQuantity,
              purchaseLimitText: purchaseLimitText,
              priceText: priceText,
              totalPriceText: totalPriceText,
              hasSizeGuide: hasSizeGuide,
              onOpenVariantsSheet: onOpenVariantsSheet ?? onArrowTap,
              onSizeGuideTap: onSizeGuideTap,
              onIncrement: onIncrementQuantity,
              onDecrement: onDecrementQuantity,
              attributeGroups: attributeGroups,
              selectedAttributes: selectedAttributes,
              onSelectAttribute: onSelectAttribute,
              isOptionCompatible: isOptionCompatible,
              isOptionInStock: isOptionInStock,
            ),
          ],
        );

        if (isSplit) {
          return Row(
            key: const ValueKey('product_details_split_header'),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 5,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 540),
                  child: gallery,
                ),
              ),
              const SizedBox(width: 28),
              Expanded(
                flex: 6,
                child: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: infoSection,
                ),
              ),
            ],
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Full-width (within parent 12px margin) frameless 4:5 gallery
            gallery,

            SizedBox(height: fullBleedGallery ? 0 : 16),

            // Editorial info & selection with generous whitespace
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: contentHorizontalPadding,
              ),
              child: infoSection,
            ),
          ],
        );
      },
    );
  }
}

/// قسم اختيار الخصائص والكمية والمبلغ الإجمالي بأسلوب مفتوح وبسيط بدون إطارات متداخلة
class _ProductSelectionAndQuantitySection extends StatelessWidget {
  final bool hasVariations;
  final List<String> selectedChips;
  final int quantity;
  final int minQuantity;
  final int? maxQuantity;
  final String? purchaseLimitText;
  final String priceText;
  final String? totalPriceText;
  final bool hasSizeGuide;
  final VoidCallback? onOpenVariantsSheet;
  final VoidCallback? onSizeGuideTap;
  final VoidCallback? onIncrement;
  final VoidCallback? onDecrement;

  final List<ProductAttributeGroup> attributeGroups;
  final Map<String, String> selectedAttributes;
  final void Function(String groupId, String optionId)? onSelectAttribute;
  final bool Function(String groupId, String optionId)? isOptionCompatible;
  final bool Function(String groupId, String optionId)? isOptionInStock;

  const _ProductSelectionAndQuantitySection({
    required this.hasVariations,
    required this.selectedChips,
    required this.quantity,
    this.minQuantity = 1,
    this.maxQuantity,
    this.purchaseLimitText,
    required this.priceText,
    this.totalPriceText,
    required this.hasSizeGuide,
    this.onOpenVariantsSheet,
    this.onSizeGuideTap,
    this.onIncrement,
    this.onDecrement,
    this.attributeGroups = const [],
    this.selectedAttributes = const {},
    this.onSelectAttribute,
    this.isOptionCompatible,
    this.isOptionInStock,
  });

  bool get _shouldShowVariations =>
      hasVariations && (attributeGroups.isNotEmpty || selectedChips.isNotEmpty);

  @override
  Widget build(BuildContext context) {
    final surfaceTint = context.isDark ? context.card : const Color(0xFFFAF5F8);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_shouldShowVariations) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
            decoration: BoxDecoration(
              color: context.card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: context.border.withValues(alpha: 0.65),
                width: 0.8,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: context.primary.withValues(
                          alpha: context.isDark ? 0.16 : 0.08,
                        ),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.tune_rounded,
                        size: 15,
                        color: context.primary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'الخصائص',
                      style: TextStyle(
                        color: context.foreground,
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                      ),
                    ),
                    const Spacer(),
                    if (onOpenVariantsSheet != null)
                      InkWell(
                        onTap: onOpenVariantsSheet,
                        borderRadius: BorderRadius.circular(999),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4.5,
                          ),
                          decoration: BoxDecoration(
                            color: context.primary.withValues(
                              alpha: context.isDark ? 0.16 : 0.07,
                            ),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'عرض الكل',
                                style: TextStyle(
                                  color: context.primary,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(width: 2),
                              Icon(
                                Icons.arrow_forward_ios_rounded,
                                size: 9.5,
                                color: context.primary,
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                _buildInteractiveOptions(context),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],

        // Tactile Quantity Stepper & Total Price Strip
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: surfaceTint,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: context.isDark
                  ? context.border.withValues(alpha: 0.55)
                  : context.primary.withValues(alpha: 0.08),
              width: 0.8,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    'الكمية',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: context.foreground,
                      fontWeight: FontWeight.w800,
                      fontSize: 13.5,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: context.isDark ? context.background : Colors.white,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: context.border.withValues(alpha: 0.55),
                        width: 0.7,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _QuantityButton(
                          icon: Icons.remove_rounded,
                          enabled: quantity > minQuantity,
                          onTap: onDecrement,
                        ),
                        Container(
                          constraints: const BoxConstraints(minWidth: 30),
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Text(
                            '$quantity',
                            style: TextStyle(
                              color: context.foreground,
                              fontWeight: FontWeight.w900,
                              fontSize: 14.5,
                            ),
                          ),
                        ),
                        _QuantityButton(
                          icon: Icons.add_rounded,
                          enabled:
                              maxQuantity == null || quantity < maxQuantity!,
                          onTap: onIncrement,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          'الإجمالي',
                          style: TextStyle(
                            color: context.mutedForeground,
                            fontWeight: FontWeight.w600,
                            fontSize: 11,
                          ),
                        ),
                        const SizedBox(height: 2),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerEnd,
                          child: Text(
                            totalPriceText ?? priceText,
                            maxLines: 1,
                            style: TextStyle(
                              color: context.primary,
                              fontWeight: FontWeight.w900,
                              fontSize: 16.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (purchaseLimitText != null &&
                  purchaseLimitText!.trim().isNotEmpty) ...[
                const SizedBox(height: 10),
                Divider(
                  height: 1,
                  thickness: 0.6,
                  color: context.border.withValues(alpha: 0.45),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      size: 14.5,
                      color: (maxQuantity != null && quantity >= maxQuantity!)
                          ? context.warning
                          : context.primary.withValues(alpha: 0.8),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        purchaseLimitText!,
                        style: TextStyle(
                          color:
                              (maxQuantity != null && quantity >= maxQuantity!)
                              ? context.warning
                              : context.mutedForeground,
                          fontWeight: FontWeight.w700,
                          fontSize: 11.5,
                          height: 1.3,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildInteractiveOptions(BuildContext context) {
    if (attributeGroups.isEmpty) {
      if (selectedChips.isNotEmpty) {
        return Wrap(
          spacing: 8,
          runSpacing: 6,
          children: selectedChips.map((chip) {
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: context.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                chip,
                style: TextStyle(
                  color: context.primary,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            );
          }).toList(),
        );
      }
      return const SizedBox.shrink();
    }

    return ProductAttributeSelector(
      groups: attributeGroups,
      selectedAttributes: selectedAttributes,
      onSelect: onSelectAttribute,
      isOptionCompatible: isOptionCompatible,
      isOptionInStock: isOptionInStock,
      hasSizeGuide: hasSizeGuide,
      onSizeGuideTap: onSizeGuideTap,
      groupSpacing: 12,
    );
  }
}

class _QuantityButton extends StatelessWidget {
  final IconData icon;
  final bool enabled;
  final VoidCallback? onTap;

  const _QuantityButton({
    required this.icon,
    required this.enabled,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: enabled
          ? () {
              HapticFeedback.selectionClick();
              onTap?.call();
            }
          : null,
      customBorder: const CircleBorder(),
      child: Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: enabled
              ? context.primary.withValues(alpha: context.isDark ? 0.16 : 0.08)
              : Colors.transparent,
          shape: BoxShape.circle,
        ),
        child: Icon(
          icon,
          size: 16,
          color: enabled
              ? context.primary
              : context.mutedForeground.withValues(alpha: 0.35),
        ),
      ),
    );
  }
}

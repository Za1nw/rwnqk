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
  final int? maxQuantity;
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
    this.maxQuantity,
    this.onIncrementQuantity,
    this.onDecrementQuantity,
    this.totalPriceText,
    this.attributeGroups = const [],
    this.selectedAttributes = const {},
    this.onSelectAttribute,
    this.isOptionCompatible,
    this.isOptionInStock,
    this.onShare,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final w = c.maxWidth;
        final isCompact = w < 360;
        final isSplit = w >= 720;
        final isWide = w > 520;

        final radius = isWide ? 18.0 : 16.0;
        final padH = isSplit ? 20.0 : (isWide ? 16.0 : 14.0);
        final padV = isSplit ? 18.0 : (isWide ? 14.0 : 12.0);

        final titleSize = isCompact ? 16.0 : (isWide ? 20.0 : 18.0);
        final priceSize = isCompact ? 22.0 : (isWide ? 30.0 : 26.0);
        final descSize = isCompact ? 12.6 : 13.0;
        final rowGap = isCompact ? 8.0 : 10.0;

        final gallery = ProductDetailsHeaderGallery(
          images: images,
          selectedIndex: selectedImageIndex,
          radius: isSplit ? 14.0 : radius,
          isFavorite: isFavorite,
          onFavorite: onFavorite,
          discountText: discountText,
        );

        final infoSection = Padding(
          padding: EdgeInsets.fromLTRB(padH, padV, padH, padH),
          child: Column(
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

              const SizedBox(height: 14),

              // 3. Selection & Quantity Section (معروض مباشرة دون الحاجة لفتح نافذة الخيارات)
              _ProductSelectionAndQuantitySection(
                hasVariations: hasVariations,
                selectedChips: selectedChips,
                quantity: quantity,
                maxQuantity: maxQuantity,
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
          ),
        );

        return Container(
          decoration: BoxDecoration(
            color: context.card,
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(color: context.border),
            boxShadow: context.isDark
                ? const []
                : [
                    BoxShadow(
                      color: context.shadow.withValues(alpha: 0.05),
                      blurRadius: 14,
                      offset: const Offset(0, 6),
                    ),
                  ],
          ),
          clipBehavior: Clip.antiAlias,
          child: isSplit
              ? Row(
                  key: const ValueKey('product_details_split_header'),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 5,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(14, 14, 6, 14),
                        child: gallery,
                      ),
                    ),
                    Expanded(flex: 6, child: infoSection),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 1. Gallery
                    Padding(
                      padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
                      child: gallery,
                    ),

                    // 2. Info & Selection Card
                    infoSection,
                  ],
                ),
        );
      },
    );
  }
}

/// بطاقة عرض الخصائص المحددة والكمية والمبلغ الإجمالي مباشرة في الصفحة
class _ProductSelectionAndQuantitySection extends StatelessWidget {
  final bool hasVariations;
  final List<String> selectedChips;
  final int quantity;
  final int? maxQuantity;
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
    this.maxQuantity,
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
    return Container(
      decoration: BoxDecoration(
        color: context.background,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.border.withValues(alpha: 0.55)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          // 1. إذا كان للمنتج خيارات/خصائص فعلية (_shouldShowVariations)
          if (_shouldShowVariations) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
              child: Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: context.primary.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Icon(
                      Icons.tune_rounded,
                      color: context.primary,
                      size: 17,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'الخصائص',
                    style: TextStyle(
                      color: context.foreground,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  const Spacer(),
                  if (onOpenVariantsSheet != null)
                    InkWell(
                      onTap: onOpenVariantsSheet,
                      borderRadius: BorderRadius.circular(6),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 3,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'المزيد',
                              style: TextStyle(
                                color: context.mutedForeground,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Icon(
                              Icons.arrow_forward_ios_rounded,
                              size: 9.5,
                              color: context.mutedForeground,
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),

            // خيارات الخصائص المباشرة التفاعلية
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: _buildInteractiveOptions(context),
            ),

            Divider(
              height: 1,
              thickness: 0.6,
              color: context.border.withValues(alpha: 0.4),
            ),
          ],

          // صف اختيار الكمية وعرض المبلغ الإجمالي مباشرة
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            child: Row(
              children: [
                // مغير الكمية (- 1 +)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'الكمية:',
                      style: TextStyle(
                        color: context.foreground,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      decoration: BoxDecoration(
                        color: context.card,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: context.border.withValues(alpha: 0.6),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _QuantityButton(
                            icon: Icons.remove_rounded,
                            enabled: quantity > 1,
                            onTap: onDecrement,
                          ),
                          Container(
                            constraints: const BoxConstraints(minWidth: 32),
                            alignment: Alignment.center,
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Text(
                              '$quantity',
                              style: TextStyle(
                                color: context.foreground,
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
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
                  ],
                ),

                const SizedBox(width: 8),

                // المبلغ الإجمالي بناءً على الخصائص والكمية المحددة
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        'المجموع',
                        style: TextStyle(
                          color: context.mutedForeground,
                          fontWeight: FontWeight.w700,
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
                            fontWeight: FontWeight.w800,
                            fontSize: 15.5,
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

  Widget _buildInteractiveOptions(BuildContext context) {
    if (attributeGroups.isEmpty) {
      if (selectedChips.isNotEmpty) {
        return Wrap(
          spacing: 6,
          runSpacing: 4,
          children: selectedChips.map((chip) {
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
              decoration: BoxDecoration(
                color: context.card,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: context.primary.withValues(alpha: 0.25),
                ),
              ),
              child: Text(
                chip,
                style: TextStyle(
                  color: context.primary,
                  fontWeight: FontWeight.w800,
                  fontSize: 11.5,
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
      groupSpacing: 10,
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
      borderRadius: BorderRadius.circular(9),
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Icon(
          icon,
          size: 16,
          color: enabled
              ? context.foreground
              : context.mutedForeground.withValues(alpha: 0.4),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/utils/app_money_utils.dart';
import 'package:rwnaqk_frontend/core/widgets/app_network_image.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_product_item.dart';

/// بطاقة عنصر السلة بتصميم فاخر ومختلف
/// - هيكل عصري يبرز صور وفئات وأسعار المنتجات بوضوح استثنائي
/// - كبسولة كمية مخصصة ومريحة للمستخدم
/// - تناسق لوني مثالي في الوضعين الليلي والنهاري
class CartItemTile extends StatelessWidget {
  final HomeProductItem item;
  final int quantity;
  final bool canIncrement;
  final bool canDecrement;
  final String? variantText;
  final double? rating;
  final int? reviewsCount;

  final VoidCallback onRemove;
  final VoidCallback onIncrement;
  final VoidCallback onDecrement;
  final VoidCallback? onTap;

  const CartItemTile({
    super.key,
    required this.item,
    required this.quantity,
    this.canIncrement = true,
    this.canDecrement = true,
    required this.onRemove,
    required this.onIncrement,
    required this.onDecrement,
    this.variantText,
    this.rating,
    this.reviewsCount,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hasDiscount = item.hasDiscount;
    final salePrice = item.salePrice;
    final originalPrice = item.price;
    final lineTotal = salePrice * quantity;
    final brandTitle = item.brand.isNotEmpty ? item.brand : 'رَوْنَقُك';
    final stock = item.stockText.isNotEmpty
        ? item.stockText
        : 'متوفر في المخزون';
    final isOutOfStock =
        item.isOutOfStock ||
        stock.contains('غير متوفر') ||
        stock.toLowerCase().contains('out of stock');
    final isLowStock =
        !isOutOfStock && (stock.contains('متبقي') || stock.contains('قليل'));
    final stockColor = isOutOfStock
        ? context.destructive
        : isLowStock
        ? context.warning
        : context.success;

    final minLimit = item.effectiveMinPurchaseQty;
    final maxLimit = item.effectiveMaxPurchaseQty;
    final hasPurchaseLimits = minLimit > 1 || maxLimit != null;
    final purchaseLimitLabel = hasPurchaseLimits
        ? (minLimit > 1 && maxLimit != null
              ? 'الحد: $minLimit - $maxLimit'
              : (minLimit > 1
                    ? 'الأدنى: $minLimit'
                    : 'الأعلى: $maxLimit'))
        : null;

    return Container(
      decoration: BoxDecoration(
        color: context.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: context.border,
          width: 1.1,
        ),
        boxShadow: isDark
            ? const []
            : [
                BoxShadow(
                  color: context.shadow.withValues(alpha: 0.04),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Top Content Row: Image + Main Details + Delete
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Product Thumbnail
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            width: 96,
                            height: 104,
                            color: context.background,
                            child: AppNetworkImage(
                              url: item.imageUrl,
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                        if (hasDiscount)
                          PositionedDirectional(
                            top: 6,
                            start: 6,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: BrandColors.burgundy,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                item.discountBadgeText ?? '',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w900,
                                  fontFamily: 'Cairo',
                                  height: 1.1,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),

                    const SizedBox(width: 12),

                    // Product Information
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Brand Pill + Delete Button
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: context.primary.withValues(
                                    alpha: isDark ? 0.14 : 0.08,
                                  ),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  brandTitle,
                                  style: TextStyle(
                                    color: context.primary,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    fontFamily: 'Cairo',
                                  ),
                                ),
                              ),

                              // Quick Delete Icon Button
                              InkWell(
                                onTap: onRemove,
                                borderRadius: BorderRadius.circular(8),
                                child: Container(
                                  padding: const EdgeInsets.all(5),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFEF4444).withValues(
                                      alpha: isDark ? 0.14 : 0.10,
                                    ),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Icon(
                                    Icons.delete_outline_rounded,
                                    size: 18,
                                    color: Color(0xFFEF4444),
                                  ),
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 6),

                          // Product Title
                          Text(
                            item.title.tr,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: context.foreground,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              fontFamily: 'Cairo',
                              height: 1.25,
                            ),
                          ),

                          // Variations (Size / Color)
                          if (variantText != null &&
                              variantText!.trim().isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              variantText!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: context.mutedForeground,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                fontFamily: 'Cairo',
                              ),
                            ),
                          ],

                          const SizedBox(height: 6),

                          // Stock indicator & purchase limits
                          Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 8,
                            runSpacing: 2,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: BoxDecoration(
                                      color: stockColor,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    stock == 'متوفر في المخزون'
                                        ? 'متوفر'
                                        : (stock.contains('غير متوفر')
                                              ? 'غير متوفر'
                                              : 'متوفر'),
                                    style: TextStyle(
                                      color: stockColor,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      fontFamily: 'Cairo',
                                    ),
                                  ),
                                ],
                              ),
                              if (purchaseLimitLabel != null)
                                Text(
                                  purchaseLimitLabel,
                                  style: TextStyle(
                                    color: context.mutedForeground,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    fontFamily: 'Cairo',
                                  ),
                                ),
                            ],
                          ),

                          const SizedBox(height: 6),

                          // Unit price
                          Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 6,
                            children: [
                              Text(
                                AppMoneyUtils.riyal(salePrice),
                                style: TextStyle(
                                  color: context.primary,
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w900,
                                  fontFamily: 'Cairo',
                                ),
                              ),
                              if (hasDiscount)
                                Text(
                                  AppMoneyUtils.riyal(originalPrice),
                                  style: TextStyle(
                                    color: context.mutedForeground,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    decoration: TextDecoration.lineThrough,
                                    fontFamily: 'Cairo',
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 10),

                // Divider line
                Divider(
                  height: 1,
                  thickness: 1,
                  color: context.border,
                ),

                const SizedBox(height: 10),

                // Bottom Controls Row: Custom Stepper + Line Total
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Custom Capsule Stepper
                    _buildStepperCapsule(context, isDark: isDark),

                    // Item Line Subtotal
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${Tk.cartTotal.tr}: ',
                          style: TextStyle(
                            color: context.mutedForeground,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            fontFamily: 'Cairo',
                          ),
                        ),
                        Text(
                          AppMoneyUtils.riyal(lineTotal),
                          style: TextStyle(
                            color: context.foreground,
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                            fontFamily: 'Cairo',
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// كبسولة الكمية ذات التصميم المريح
  Widget _buildStepperCapsule(BuildContext context, {required bool isDark}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
      decoration: BoxDecoration(
        color: context.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Decrement Button
          _stepperButton(
            context,
            icon: Icons.remove_rounded,
            onTap: onDecrement,
            enabled: canDecrement,
          ),

          // Quantity text
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Text(
              '$quantity',
              style: TextStyle(
                color: context.foreground,
                fontSize: 13.5,
                fontWeight: FontWeight.w900,
                fontFamily: 'Cairo',
              ),
            ),
          ),

          // Increment Button
          _stepperButton(
            context,
            icon: Icons.add_rounded,
            onTap: onIncrement,
            isHighlight: true,
            enabled: canIncrement,
          ),
        ],
      ),
    );
  }

  Widget _stepperButton(
    BuildContext context, {
    required IconData icon,
    required VoidCallback onTap,
    bool isHighlight = false,
    bool enabled = true,
  }) {
    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: !enabled
              ? context.muted
              : isHighlight
              ? context.primary
              : context.card,
          borderRadius: BorderRadius.circular(8),
          border: !isHighlight ? Border.all(color: context.border) : null,
        ),
        child: Center(
          child: Icon(
            icon,
            size: 16,
            color: !enabled
                ? context.mutedForeground.withValues(alpha: 0.5)
                : isHighlight
                ? context.primaryForeground
                : context.foreground,
          ),
        ),
      ),
    );
  }
}

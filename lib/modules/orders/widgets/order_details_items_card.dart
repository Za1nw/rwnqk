import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/utils/app_money_utils.dart';
import 'package:rwnaqk_frontend/core/widgets/app_network_image.dart';
import 'package:rwnaqk_frontend/modules/orders/data/models/order_details_model.dart';
import 'package:rwnaqk_frontend/modules/orders/widgets/order_details_section_card.dart';

class OrderDetailsItemsCard extends StatelessWidget {
  final List<OrderDetailsItem> items;
  final void Function(OrderDetailsItem item)? onReviewItem;

  const OrderDetailsItemsCard({
    super.key,
    required this.items,
    this.onReviewItem,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final accentColor = context.primary;

    return OrderDetailsSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: isDark ? 0.16 : 0.08),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(
                  Icons.shopping_bag_outlined,
                  size: 17,
                  color: accentColor,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  Tk.ordersDetailsItems.tr,
                  style: TextStyle(
                    color: context.foreground,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w900,
                    fontFamily: 'Cairo',
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: isDark ? 0.14 : 0.08),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${items.length} منتجات',
                  style: TextStyle(
                    color: accentColor,
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                    fontFamily: 'Cairo',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (items.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 12),
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.03)
                    : const Color(0xFFFAF6F9),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  Icon(
                    Icons.inventory_2_outlined,
                    size: 28,
                    color: isDark ? Colors.white38 : const Color(0xFF9A8390),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'لا توجد منتجات متوفرة في هذا الطلب',
                    style: TextStyle(
                      color: isDark ? Colors.white60 : const Color(0xFF6E5664),
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                      fontFamily: 'Cairo',
                    ),
                  ),
                ],
              ),
            )
          else
            ...List.generate(items.length, (index) {
              final item = items[index];
              final hasDiscount = item.hasDiscount;
              final originalLineTotal = item.effectiveOriginalLineTotal;
              final originalUnitPrice = item.effectiveOriginalUnitPrice;

              return Padding(
                padding: EdgeInsets.only(
                  bottom: index == items.length - 1 ? 0 : 12,
                ),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: context.background,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: context.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Product Image Thumbnail
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              width: 68,
                              height: 74,
                              decoration: BoxDecoration(
                                color: context.muted,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: context.border),
                              ),
                              child: (item.imageUrl ?? '').trim().isNotEmpty
                                  ? AppNetworkImage(
                                      url: item.imageUrl!.trim(),
                                      width: 68,
                                      height: 74,
                                      fit: BoxFit.contain,
                                      errorWidget: _ItemFallbackIcon(
                                        accentColor: accentColor,
                                      ),
                                    )
                                  : _ItemFallbackIcon(accentColor: accentColor),
                            ),
                          ),
                          const SizedBox(width: 12),

                          // Product Title, Selected Attributes & Pricing
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: context.foreground,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13.5,
                                    fontFamily: 'Cairo',
                                    height: 1.3,
                                  ),
                                ),

                                // Selected Variation Attributes
                                if (item.attributes.isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 5,
                                    children: item.attributes
                                        .map(
                                          (attr) => Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 3,
                                            ),
                                            decoration: BoxDecoration(
                                              color: isDark
                                                  ? Colors.white.withValues(
                                                      alpha: 0.06,
                                                    )
                                                  : Colors.white,
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                              border: Border.all(
                                                color: isDark
                                                    ? Colors.white.withValues(
                                                        alpha: 0.10,
                                                      )
                                                    : BrandColors.burgundy
                                                          .withValues(
                                                            alpha: 0.10,
                                                          ),
                                              ),
                                            ),
                                            child: Text(
                                              attr.displayLabel,
                                              style: TextStyle(
                                                color: isDark
                                                    ? Colors.white70
                                                    : const Color(0xFF5D4653),
                                                fontWeight: FontWeight.w700,
                                                fontSize: 11,
                                                fontFamily: 'Cairo',
                                              ),
                                            ),
                                          ),
                                        )
                                        .toList(growable: false),
                                  ),
                                ] else if (item.subtitle.trim().isNotEmpty &&
                                    !item.subtitle
                                        .trim()
                                        .toUpperCase()
                                        .startsWith('SKU-')) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    item.subtitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: isDark
                                          ? Colors.white60
                                          : const Color(0xFF6E5664),
                                      fontWeight: FontWeight.w600,
                                      fontSize: 11.5,
                                      fontFamily: 'Cairo',
                                    ),
                                  ),
                                ],

                                const SizedBox(height: 8),

                                // Quantity & Unit Price (before/after discount)
                                Wrap(
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  spacing: 8,
                                  runSpacing: 4,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: accentColor.withValues(
                                          alpha: isDark ? 0.16 : 0.09,
                                        ),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        Tk.cartQty.trParams({
                                          'count': '${item.quantity}',
                                        }),
                                        style: TextStyle(
                                          color: accentColor,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 11,
                                          fontFamily: 'Cairo',
                                        ),
                                      ),
                                    ),
                                    if (hasDiscount &&
                                        originalUnitPrice != null)
                                      Text(
                                        AppMoneyUtils.riyal(originalUnitPrice),
                                        style: TextStyle(
                                          color: isDark
                                              ? Colors.white38
                                              : const Color(0xFF9A8390),
                                          fontWeight: FontWeight.w600,
                                          fontSize: 11.5,
                                          fontFamily: 'Cairo',
                                          decoration:
                                              TextDecoration.lineThrough,
                                        ),
                                      ),
                                    Text(
                                      '${AppMoneyUtils.riyal(item.unitPrice)} / للقطعة',
                                      style: TextStyle(
                                        color: isDark
                                            ? Colors.white70
                                            : const Color(0xFF6E5664),
                                        fontWeight: FontWeight.w700,
                                        fontSize: 11.5,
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
                      Divider(height: 1, color: context.border),
                      const SizedBox(height: 8),

                      // Bottom Row: Line Total (Before & After Discount) + Review CTA
                      Row(
                        children: [
                          Expanded(
                            child: Wrap(
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 8,
                              runSpacing: 2,
                              children: [
                                Text(
                                  'الإجمالي:',
                                  style: TextStyle(
                                    color: context.mutedForeground,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                    fontFamily: 'Cairo',
                                  ),
                                ),
                                if (hasDiscount && originalLineTotal != null)
                                  Text(
                                    AppMoneyUtils.riyal(originalLineTotal),
                                    style: TextStyle(
                                      color: isDark
                                          ? Colors.white38
                                          : const Color(0xFF9A8390),
                                      fontWeight: FontWeight.w600,
                                      fontSize: 12,
                                      fontFamily: 'Cairo',
                                      decoration: TextDecoration.lineThrough,
                                    ),
                                  ),
                                Text(
                                  AppMoneyUtils.riyal(item.lineTotal),
                                  style: TextStyle(
                                    color: accentColor,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 13.5,
                                    fontFamily: 'Cairo',
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (onReviewItem != null)
                            InkWell(
                              onTap: () => onReviewItem!(item),
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: accentColor.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: accentColor.withValues(alpha: 0.35),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.star_rate_rounded,
                                      size: 14,
                                      color: accentColor,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      'تقييم',
                                      style: TextStyle(
                                        color: accentColor,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 11.5,
                                        fontFamily: 'Cairo',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _ItemFallbackIcon extends StatelessWidget {
  final Color accentColor;

  const _ItemFallbackIcon({required this.accentColor});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Icon(
        Icons.inventory_2_outlined,
        color: accentColor.withValues(alpha: 0.75),
        size: 26,
      ),
    );
  }
}

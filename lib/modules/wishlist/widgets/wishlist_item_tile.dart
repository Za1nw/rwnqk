import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/widgets/app_network_image.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_product_item.dart';

class WishlistItemTile extends StatelessWidget {
  final HomeProductItem item;
  final VoidCallback? onTap;
  final VoidCallback? onRemove;
  final VoidCallback onAddToCart;
  final String? variantText;
  final bool showRemoveButton;

  const WishlistItemTile({
    super.key,
    required this.item,
    required this.onAddToCart,
    this.onRemove,
    this.onTap,
    this.variantText,
    this.showRemoveButton = true,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final hasDiscount = item.hasDiscount;
    final salePrice = item.salePrice;
    final originalPrice = item.price;
    final w = MediaQuery.sizeOf(context).width;
    final isSmall = w < 360;

    final brandName = item.brand.trim().isNotEmpty
        ? item.brand.tr
        : (item.material != null && item.material!.trim().isNotEmpty
              ? item.material!.tr
              : 'رَوْنَقُك');

    return Container(
      decoration: BoxDecoration(
        color: context.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.border, width: 1.1),
        boxShadow: isDark
            ? const []
            : [
                BoxShadow(
                  color: context.shadow.withValues(alpha: 0.04),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          splashColor: context.primary.withValues(alpha: 0.08),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Product Image with Discount & Rating Badges
                _WishlistProductThumbnail(
                  imageUrl: item.imageUrl,
                  discountText: item.discountBadgeText,
                  rating: 4.8,
                  isDark: isDark,
                ),

                const SizedBox(width: 12),

                // 2. Product Information & Actions
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Top Row: Brand & Delete Button
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Text(
                              brandName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: context.primary.withValues(alpha: 0.9),
                                fontWeight: FontWeight.w700,
                                fontSize: 11,
                                fontFamily: 'Cairo',
                                height: 1.1,
                              ),
                            ),
                          ),
                          if (showRemoveButton && onRemove != null)
                            InkWell(
                              onTap: onRemove,
                              borderRadius: BorderRadius.circular(999),
                              child: Padding(
                                padding: const EdgeInsets.all(4),
                                child: const Icon(
                                  Icons.delete_outline_rounded,
                                  size: 20,
                                  color: Color(0xFFEF4444),
                                ),
                              ),
                            ),
                        ],
                      ),

                      const SizedBox(height: 4),

                      // Title
                      Text(
                        item.title.tr,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: context.foreground,
                          fontWeight: FontWeight.w800,
                          fontSize: isSmall ? 13 : 14,
                          fontFamily: 'Cairo',
                          height: 1.25,
                        ),
                      ),

                      // Variant Chip if available
                      if (variantText != null &&
                          variantText!.trim().isNotEmpty) ...[
                        const SizedBox(height: 5),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: context.muted,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            variantText!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: context.mutedForeground,
                              fontWeight: FontWeight.w600,
                              fontSize: 10.5,
                              fontFamily: 'Cairo',
                            ),
                          ),
                        ),
                      ],

                      const SizedBox(height: 6),

                      // Stock status
                      Builder(
                        builder: (context) {
                          final isOutOfStock = item.isOutOfStock;
                          final stockLabel = isOutOfStock
                              ? 'غير متوفر'
                              : 'متوفر';
                          final statusColor = isOutOfStock
                              ? context.destructive
                              : context.success;
                          return Row(
                            children: [
                              Container(
                                width: 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: statusColor,
                                ),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                stockLabel,
                                style: TextStyle(
                                  color: statusColor,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  fontFamily: 'Cairo',
                                ),
                              ),
                            ],
                          );
                        },
                      ),

                      const SizedBox(height: 10),

                      // Bottom Row: Price & Add to Cart Button
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          // Price in Yemeni Rial (ر.ي)
                          Expanded(
                            child: Wrap(
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 6,
                              children: [
                                Text(
                                  '${salePrice.toStringAsFixed(0)} ر.ي',
                                  style: TextStyle(
                                    color: context.primary,
                                    fontWeight: FontWeight.w900,
                                    fontSize: isSmall ? 14 : 15.5,
                                    fontFamily: 'Cairo',
                                  ),
                                ),
                                if (hasDiscount)
                                  Text(
                                    '${originalPrice.toStringAsFixed(0)} ر.ي',
                                    style: TextStyle(
                                      color: context.mutedForeground,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 11,
                                      fontFamily: 'Cairo',
                                      decoration: TextDecoration.lineThrough,
                                    ),
                                  ),
                              ],
                            ),
                          ),

                          const SizedBox(width: 8),

                          // Quick Add to Cart button
                          Builder(
                            builder: (context) {
                              final isOutOfStock = item.isOutOfStock;
                              return InkWell(
                                onTap: isOutOfStock ? null : onAddToCart,
                                borderRadius: BorderRadius.circular(12),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 7,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isOutOfStock
                                        ? context.muted
                                        : context.primary,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        isOutOfStock
                                            ? Icons.remove_shopping_cart_outlined
                                            : Icons.shopping_bag_outlined,
                                        size: 15,
                                        color: isOutOfStock
                                            ? context.mutedForeground
                                            : context.primaryForeground,
                                      ),
                                      const SizedBox(width: 5),
                                      Text(
                                        isOutOfStock ? 'غير متوفر' : 'أضف للسلة',
                                        style: TextStyle(
                                          color: isOutOfStock
                                              ? context.mutedForeground
                                              : context.primaryForeground,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 11.5,
                                          fontFamily: 'Cairo',
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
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

class _WishlistProductThumbnail extends StatelessWidget {
  final String imageUrl;
  final String? discountText;
  final double rating;
  final bool isDark;

  const _WishlistProductThumbnail({
    required this.imageUrl,
    required this.discountText,
    required this.rating,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    const size = 104.0;
    final hasDiscount = discountText != null && discountText!.isNotEmpty;

    return Stack(
      children: [
        // Image Container with graceful luxury fallback
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            color: context.muted,
            border: Border.all(color: context.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: imageUrl.trim().isNotEmpty
              ? AppNetworkImage(url: imageUrl, fit: BoxFit.cover)
              : Center(
                  child: Icon(
                    Icons.checkroom_rounded,
                    size: 34,
                    color: context.mutedForeground.withValues(alpha: 0.5),
                  ),
                ),
        ),

        // Discount Badge (-20%)
        if (hasDiscount)
          PositionedDirectional(
            top: 6,
            start: 6,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: BrandColors.burgundy,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                discountText!,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 10,
                  fontFamily: 'Cairo',
                  height: 1.1,
                ),
              ),
            ),
          ),

        // Rating Badge (★ 4.8)
        PositionedDirectional(
          bottom: 6,
          start: 6,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.65),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.star_rounded,
                  size: 11,
                  color: Color(0xFFFFB300),
                ),
                const SizedBox(width: 2),
                Text(
                  rating.toStringAsFixed(1),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 9.5,
                    fontFamily: 'Cairo',
                    height: 1.1,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

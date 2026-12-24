import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/widgets/app_network_image.dart';
import 'package:rwnaqk_frontend/core/widgets/common/app_action_icon_button.dart';
import 'package:rwnaqk_frontend/core/widgets/dialogs/favorite_added_dialog.dart';
import 'package:rwnaqk_frontend/modules/checkout/widgets/product_discount_ribbon.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_product_item.dart';
import 'package:rwnaqk_frontend/modules/wishlist/providers/wishlist_providers.dart';

class ProductCardImageSection extends ConsumerWidget {
  final HomeProductItem item;
  final String imageUrl;
  final double radius;
  final double aspectRatio;

  const ProductCardImageSection({
    super.key,
    required this.item,
    required this.imageUrl,
    required this.radius,
    this.aspectRatio = 0.84,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isFav = ref.watch(wishlistProvider.select((s) => s.isInWishlist(item.id)));
    final discountBadge = item.discountBadgeText;

    return AspectRatio(
      aspectRatio: aspectRatio,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Background Image with Luxury Fallback
          Positioned.fill(
            child: AppNetworkImage(
              url: imageUrl,
              fit: BoxFit.cover,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(radius),
                topRight: Radius.circular(radius),
              ),
              backgroundColor: context.muted,
            ),
          ),

          // Discount Badge (Direction-Safe Top-Start)
          if (discountBadge != null)
            PositionedDirectional(
              top: 8,
              start: 8,
              child: ProductDiscountRibbon(text: discountBadge),
            ),

          // Wishlist Action Button (Direction-Safe Top-End)
          PositionedDirectional(
            top: 8,
            end: 8,
            child: AppActionIconButton(
              icon: isFav
                  ? Icons.favorite_rounded
                  : Icons.favorite_border_rounded,
              onTap: () {
                final wasFav = isFav;
                ref.read(wishlistProvider.notifier).toggle(item);

                if (!wasFav) {
                  FavoriteAddedDialog.show(context);
                }
              },
              size: 32,
              iconSize: 16,
              backgroundColor: context.background.withValues(alpha: 0.92),
              iconColor: isFav
                  ? const Color(0xFFD32F2F)
                  : context.foreground.withValues(alpha: 0.75),
            ),
          ),
        ],
      ),
    );
  }
}

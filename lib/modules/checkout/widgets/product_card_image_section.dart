import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/widgets/app_network_image.dart';
import 'package:rwnaqk_frontend/core/widgets/dialogs/favorite_added_dialog.dart';
import 'package:rwnaqk_frontend/modules/checkout/widgets/product_discount_ribbon.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_product_item.dart';
import 'package:rwnaqk_frontend/modules/wishlist/providers/wishlist_providers.dart';

class ProductCardImageSection extends ConsumerWidget {
  static const double defaultAspectRatio = 0.94;

  final HomeProductItem item;
  final String imageUrl;
  final double radius;
  final double aspectRatio;

  const ProductCardImageSection({
    super.key,
    required this.item,
    required this.imageUrl,
    required this.radius,
    this.aspectRatio = defaultAspectRatio,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isFav = ref.watch(
      wishlistProvider.select((s) => s.isInWishlist(item.id)),
    );
    final discountBadge = item.discountBadgeText;
    final isDark = context.isDark;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    final neutralStageColor = Color.lerp(
      context.background,
      context.foreground,
      isDark ? 0.07 : 0.038,
    )!;

    return AspectRatio(
      aspectRatio: aspectRatio,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // 1. Clean Neutral Product Image Stage
          Positioned.fill(
            child: AppNetworkImage(
              url: imageUrl,
              fit: BoxFit.cover,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(radius),
                topRight: Radius.circular(radius),
              ),
              backgroundColor: neutralStageColor,
            ),
          ),

          // 2. Real Discount Badge Only (Top-Start)
          if (discountBadge != null)
            PositionedDirectional(
              top: 8,
              start: 8,
              child: ProductDiscountRibbon(text: discountBadge),
            ),

          // 3. Lightweight Floating Wishlist Button (Top-End, 42x42 hit area)
          PositionedDirectional(
            top: 2,
            end: 2,
            child: Semantics(
              button: true,
              selected: isFav,
              label: 'المفضلة',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  HapticFeedback.selectionClick();
                  final wasFav = isFav;
                  ref.read(wishlistProvider.notifier).toggle(item);

                  if (!wasFav) {
                    FavoriteAddedDialog.show(context);
                  }
                },
                child: SizedBox(
                  width: 42,
                  height: 42,
                  child: Center(
                    child: Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: context.background.withValues(
                          alpha: isDark ? 0.74 : 0.88,
                        ),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: AnimatedSwitcher(
                          duration: reduceMotion
                              ? Duration.zero
                              : const Duration(milliseconds: 180),
                          transitionBuilder: (child, anim) => ScaleTransition(
                            scale: anim,
                            child: FadeTransition(opacity: anim, child: child),
                          ),
                          child: Icon(
                            isFav
                                ? Icons.favorite_rounded
                                : Icons.favorite_border_rounded,
                            key: ValueKey<bool>(isFav),
                            size: 16,
                            color: isFav
                                ? const Color(0xFFD92D20)
                                : context.foreground.withValues(alpha: 0.76),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

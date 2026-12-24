import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/widgets/common/app_action_icon_button.dart';
import 'package:rwnaqk_frontend/modules/cart/providers/cart_providers.dart';
import 'package:rwnaqk_frontend/modules/wishlist/providers/wishlist_providers.dart';

/// الشريط العلوي لشاشة المفضلة [WishlistTopBar].
///
/// تمت هجرته إلى Riverpod 3 كـ ConsumerWidget مع إزالة أي Obx أو Get.find.
class WishlistTopBar extends ConsumerWidget {
  final String title;

  const WishlistTopBar({super.key, required this.title});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wishlistCount = ref.watch(
      wishlistProvider.select((s) => s.items.length),
    );
    final cartCount = ref.watch(cartProvider.select((s) => s.itemCount));
    final notifier = ref.read(wishlistProvider.notifier);
    final isDark = context.isDark;
    final canPop = Navigator.of(context).canPop();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Top Header Row: Back + Title + Count Badge + Quick Cart Button
        Row(
          children: [
            if (canPop) ...[
              AppActionIconButton(
                icon: Icons.arrow_back_ios_new_rounded,
                onTap: () => Navigator.of(context).maybePop(),
              ),
              const SizedBox(width: 10),
            ],
            // Title
            Text(
              title,
              style: TextStyle(
                color: context.foreground,
                fontWeight: FontWeight.w800,
                fontSize: 22,
                fontFamily: 'Cairo',
              ),
            ),

            const SizedBox(width: 8),

            // Items Count Chip
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              decoration: BoxDecoration(
                color: context.primary.withValues(alpha: isDark ? 0.16 : 0.10),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: context.primary.withValues(
                    alpha: isDark ? 0.35 : 0.20,
                  ),
                ),
              ),
              child: Text(
                '$wishlistCount عناصر',
                style: TextStyle(
                  color: context.primary,
                  fontWeight: FontWeight.w800,
                  fontSize: 11,
                  fontFamily: 'Cairo',
                ),
              ),
            ),

            const Spacer(),

            // Quick Cart Button with Badge
            InkWell(
              onTap: notifier.openCart,
              borderRadius: BorderRadius.circular(14),
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: context.card,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: context.border),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Icon(
                      Icons.shopping_bag_outlined,
                      size: 21,
                      color: context.foreground,
                    ),
                    if (cartCount > 0)
                      Positioned(
                        top: 8,
                        right: 8,
                        child: Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: context.destructive,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/utils/app_breakpoints.dart';
import 'package:rwnaqk_frontend/modules/checkout/widgets/product_grid_section.dart';
import 'package:rwnaqk_frontend/modules/wishlist/providers/wishlist_providers.dart';
import 'package:rwnaqk_frontend/modules/wishlist/widgets/recent_filter_row.dart';
import 'package:rwnaqk_frontend/modules/wishlist/widgets/wishlist_item_tile.dart';

/// المحتوى المتحرك لتبويبات المفضلة والمشاهدة الأخيرة [WishlistTabAnimatedBody].
class WishlistTabAnimatedBody extends ConsumerWidget {
  final bool isWishlist;

  const WishlistTabAnimatedBody({super.key, required this.isWishlist});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 280),
      reverseDuration: const Duration(milliseconds: 220),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, animation) {
        final fade = CurvedAnimation(parent: animation, curve: Curves.easeOut);
        final slide =
            Tween<Offset>(
              begin: const Offset(0.04, 0),
              end: Offset.zero,
            ).animate(
              CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
            );

        return FadeTransition(
          opacity: fade,
          child: SlideTransition(position: slide, child: child),
        );
      },
      child: isWishlist
          ? const _WishlistTabContent(key: ValueKey('wishlist_tab_content'))
          : const _RecentTabContent(key: ValueKey('recent_tab_content')),
    );
  }
}

class _WishlistTabContent extends ConsumerWidget {
  const _WishlistTabContent({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasLoaded = ref.watch(wishlistProvider.select((s) => s.hasLoaded));
    final items = ref.watch(wishlistProvider.select((s) => s.items));
    final notifier = ref.read(wishlistProvider.notifier);

    if (!hasLoaded && items.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (items.isEmpty) {
      return _WishlistEmptyState(onExplore: notifier.goToHome);
    }

    return Column(
      children: [
        // Bulk Actions Bar (Add All to Cart)
        _WishlistBulkActionBar(
          count: items.length,
          onAddAll: notifier.addAllToCart,
          onClear: notifier.clearWishlist,
        ),

        const SizedBox(height: 10),

        // Products List / Responsive Grid
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final w = constraints.maxWidth;
              final listPadding = EdgeInsets.fromLTRB(
                0,
                4,
                0,
                110 + MediaQuery.paddingOf(context).bottom,
              );

              if (w >= 680) {
                final cols = w >= 1060 ? 3 : 2;
                return GridView.builder(
                  key: const ValueKey('wishlist_grid'),
                  physics: const BouncingScrollPhysics(),
                  padding: listPadding,
                  itemCount: items.length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: cols,
                    crossAxisSpacing: 14,
                    mainAxisSpacing: 14,
                    mainAxisExtent: 168,
                  ),
                  itemBuilder: (_, i) {
                    final item = items[i];
                    return WishlistItemTile(
                      item: item,
                      onTap: () => notifier.openProduct(item),
                      onRemove: () => notifier.removeFromWishlist(item.id),
                      onAddToCart: () => notifier.addToCart(item),
                    );
                  },
                );
              }

              return ListView.separated(
                key: const ValueKey('wishlist_list'),
                physics: const BouncingScrollPhysics(),
                padding: listPadding,
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (_, i) {
                  final item = items[i];

                  return WishlistItemTile(
                    item: item,
                    onTap: () => notifier.openProduct(item),
                    onRemove: () => notifier.removeFromWishlist(item.id),
                    onAddToCart: () => notifier.addToCart(item),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

class _WishlistBulkActionBar extends StatelessWidget {
  final int count;
  final VoidCallback onAddAll;
  final VoidCallback onClear;

  const _WishlistBulkActionBar({
    required this.count,
    required this.onAddAll,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: context.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.border),
      ),
      child: Row(
        children: [
          Icon(
            Icons.inventory_2_outlined,
            size: 17,
            color: context.primary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '$count منتجات محفوظة',
              style: TextStyle(
                color: context.foreground,
                fontWeight: FontWeight.w700,
                fontSize: 12,
                fontFamily: 'Cairo',
              ),
            ),
          ),
          InkWell(
            onTap: onAddAll,
            borderRadius: BorderRadius.circular(10),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
              decoration: BoxDecoration(
                color: context.primary.withValues(alpha: isDark ? 0.16 : 0.10),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: context.primary.withValues(
                    alpha: isDark ? 0.35 : 0.25,
                  ),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.add_shopping_cart_rounded,
                    size: 14,
                    color: context.primary,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    'إضافة الكل للسلة',
                    style: TextStyle(
                      color: context.primary,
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
    );
  }
}

class _WishlistEmptyState extends StatelessWidget {
  final VoidCallback onExplore;

  const _WishlistEmptyState({required this.onExplore});

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Heart Icon Container
            Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: context.primary.withValues(alpha: isDark ? 0.12 : 0.08),
                border: Border.all(
                  color: context.primary.withValues(
                    alpha: isDark ? 0.24 : 0.16,
                  ),
                  width: 1.2,
                ),
              ),
              child: Center(
                child: Icon(
                  Icons.favorite_border_rounded,
                  size: 42,
                  color: context.primary,
                ),
              ),
            ),

            const SizedBox(height: 20),

            // Title
            Text(
              'قائمة أمنياتك فارغة',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: context.foreground,
                fontWeight: FontWeight.w900,
                fontSize: 19,
                fontFamily: 'Cairo',
              ),
            ),

            const SizedBox(height: 8),

            // Description
            Text(
              'لم تقم بحفظ أي منتجات بعد.\nاستكشف أحدث الأزياء والمنتجات الفاخرة وأضف ما يعجبك لتتسوقها لاحقاً بكل سهولة.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: context.mutedForeground,
                fontWeight: FontWeight.w600,
                fontSize: 13,
                fontFamily: 'Cairo',
                height: 1.45,
              ),
            ),

            const SizedBox(height: 24),

            // Start Shopping Button
            InkWell(
              onTap: onExplore,
              borderRadius: BorderRadius.circular(14),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 28,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: context.primary,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.shopping_bag_outlined,
                      size: 18,
                      color: context.primaryForeground,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'ابدأ التسوق الآن',
                      style: TextStyle(
                        color: context.primaryForeground,
                        fontWeight: FontWeight.w900,
                        fontSize: 13.5,
                        fontFamily: 'Cairo',
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 80),
          ],
        ),
      ),
    );
  }
}

class _RecentTabContent extends ConsumerWidget {
  const _RecentTabContent({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(wishlistProvider);
    final notifier = ref.read(wishlistProvider.notifier);

    if (state.recentlyViewed.isEmpty) {
      return Column(
        key: const ValueKey('recent_empty_column'),
        children: [
          const RecentFilterRow(),
          const SizedBox(height: 20),
          Expanded(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.history_rounded,
                    size: 46,
                    color: context.mutedForeground,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'لا توجد عناصر تمت مشاهدتها مؤخراً',
                    style: TextStyle(
                      color: context.foreground,
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                      fontFamily: 'Cairo',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    return SingleChildScrollView(
      key: const ValueKey('recent_scroll'),
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        0,
        0,
        0,
        110 + MediaQuery.paddingOf(context).bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const RecentFilterRow(),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (_, c) {
              final w = c.maxWidth;
              final cols = AppBreakpoints.productGridColumns(w);
              final ratio = w >= AppBreakpoints.compact ? 0.78 : 0.70;

              return ProductGridSection(
                items: state.recentlyViewed,
                crossAxisCount: cols,
                mainAxisSpacing: 14,
                crossAxisSpacing: 14,
                childAspectRatio: ratio,
                onTap: notifier.openProduct,
              );
            },
          ),
        ],
      ),
    );
  }
}

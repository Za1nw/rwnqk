import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/routing/app_nav.dart';
import 'package:rwnaqk_frontend/routes/app_routes.dart';
import 'package:rwnaqk_frontend/core/utils/app_breakpoints.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/listing_impression_tracker.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_product_item.dart';
import 'package:rwnaqk_frontend/modules/checkout/widgets/product_card.dart';
import 'package:rwnaqk_frontend/modules/checkout/widgets/product_card_image_section.dart';

class ListingGridSliver extends StatelessWidget {
  final List<HomeProductItem> items;
  final String source;
  final ValueChanged<HomeProductItem>? onAddToCart;
  final ValueChanged<HomeProductItem>? onProductImpression;
  final String? impressionScopeKey;
  final double horizontalPadding;

  const ListingGridSliver({
    super.key,
    required this.items,
    this.source = 'generic',
    this.onAddToCart,
    this.onProductImpression,
    this.impressionScopeKey,
    this.horizontalPadding = 16,
  });

  @override
  Widget build(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);

    return SliverPadding(
      padding: EdgeInsets.fromLTRB(horizontalPadding, 0, horizontalPadding, 0),
      sliver: SliverLayoutBuilder(
        builder: (context, constraints) {
          final crossAxisCount = constraints.crossAxisExtent >= 900
              ? 4
              : AppBreakpoints.productGridColumns(constraints.crossAxisExtent);

          const crossAxisSpacing = 12.0;
          const mainAxisSpacing = 12.0;

          final totalSpacing = crossAxisSpacing * (crossAxisCount - 1);
          final tileWidth =
              (constraints.crossAxisExtent - totalSpacing) / crossAxisCount;

          final imageHeight =
              (tileWidth - 1.6) / ProductCardImageSection.defaultAspectRatio;
          final tileHeight = ProductCard.preferredHeightForWidth(
            tileWidth,
            textScale: textScale,
          );

          return SliverGrid(
            delegate: SliverChildBuilderDelegate((context, index) {
              final item = items[index];
              final badge = _GridCardBadge.forItem(
                source: source,
                index: index,
              );

              final card = ProductCard(
                item: item,
                onTap: (_) => AppNav.toNamed(
                  AppRoutes.product,
                  arguments: {'item': item},
                ),
              );

              final content = badge == null
                  ? card
                  : Stack(
                      children: [
                        Positioned.fill(child: card),
                        PositionedDirectional(
                          top: (imageHeight - 30).clamp(8.0, imageHeight),
                          start: 8,
                          child: IgnorePointer(child: badge),
                        ),
                      ],
                    );

              if (onProductImpression == null) return content;

              return ListingImpressionTracker(
                trackingKey:
                    '${impressionScopeKey ?? source}:${item.productId}',
                onVisible: () => onProductImpression!(item),
                child: content,
              );
            }, childCount: items.length),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: crossAxisCount,
              crossAxisSpacing: crossAxisSpacing,
              mainAxisSpacing: mainAxisSpacing,
              mainAxisExtent: tileHeight,
            ),
          );
        },
      ),
    );
  }
}

class _GridCardBadge extends StatelessWidget {
  final String label;
  final IconData? icon;
  final Color background;
  final Color foreground;

  const _GridCardBadge({
    required this.label,
    this.icon,
    required this.background,
    required this.foreground,
  });

  static Widget? forItem({required String source, required int index}) {
    if (source == 'top_products' && index < 3) {
      final colors = [
        (BrandColors.gold, BrandColors.lightText),
        (const Color(0xFFE5E0E3), BrandColors.lightText),
        (const Color(0xFFD99B66), BrandColors.lightText),
      ];
      final pair = colors[index];
      return _GridCardBadge(
        label: '#${index + 1}',
        icon: Icons.workspace_premium_rounded,
        background: pair.$1,
        foreground: pair.$2,
      );
    }

    if (source == 'most_popular' && index < 3) {
      return const _GridCardBadge(
        label: 'رائج',
        icon: Icons.local_fire_department_rounded,
        background: BrandColors.burgundy,
        foreground: Colors.white,
      );
    }

    if (source == 'new_items') {
      return const _GridCardBadge(
        label: 'جديد',
        background: BrandColors.deepNight,
        foreground: BrandColors.gold,
      );
    }

    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: background.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(99),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.16),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 11.5, color: foreground),
            const SizedBox(width: 3),
          ],
          Text(
            label,
            style: TextStyle(
              color: foreground,
              fontSize: 10,
              fontWeight: FontWeight.w900,
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }
}

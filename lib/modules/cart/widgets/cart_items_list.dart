import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/utils/app_product_utils.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_product_item.dart';
import 'package:rwnaqk_frontend/modules/cart/widgets/cart_item_tile.dart';

class CartItemsList extends StatelessWidget {
  final List<HomeProductItem> items;
  final Map<String, int> quantities;
  final Map<String, int> minQuantities;
  final Map<String, int?> maxQuantities;
  final Map<String, String> variantTexts;
  final Map<String, double> ratings;
  final Map<String, int> reviewsCounts;
  final Function(String id) onRemove;
  final Function(String id) onIncrement;
  final Function(String id) onDecrement;

  const CartItemsList({
    super.key,
    required this.items,
    required this.quantities,
    this.minQuantities = const {},
    this.maxQuantities = const {},
    this.variantTexts = const {},
    this.ratings = const {},
    this.reviewsCounts = const {},
    required this.onRemove,
    required this.onIncrement,
    required this.onDecrement,
  });

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (_, i) {
        final item = items[i];
        final variant =
            variantTexts[item.id] ?? AppProductUtils.variantText(item);

        final qty = quantities[item.id] ?? 1;
        final minQty = minQuantities[item.id] ?? 1;
        final maxQty = maxQuantities[item.id];

        return CartItemTile(
          item: item,
          quantity: qty,
          canDecrement: qty > minQty,
          canIncrement: maxQty == null || qty < maxQty,
          variantText: variant,
          rating: ratings[item.id],
          reviewsCount: reviewsCounts[item.id],
          onIncrement: () => onIncrement(item.id),
          onDecrement: () => onDecrement(item.id),
          onRemove: () => onRemove(item.id),
        );
      },
    );
  }
}

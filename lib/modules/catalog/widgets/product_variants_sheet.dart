import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/utils/app_money_utils.dart';
import 'package:rwnaqk_frontend/core/widgets/app_network_image.dart';
import 'package:rwnaqk_frontend/modules/catalog/providers/catalog_providers.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/product_attribute_selector.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/product_size_guide_sheet.dart';

class ProductVariantsSheet extends ConsumerWidget {
  final String productId;

  const ProductVariantsSheet({super.key, required this.productId});

  static Future<void> show(BuildContext context, {required String productId}) {
    HapticFeedback.lightImpact();
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ProductVariantsSheet(productId: productId),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(productDetailsFamily(productId));
    final notifier = ref.read(productDetailsFamily(productId).notifier);
    final maxH = MediaQuery.of(context).size.height * 0.88;

    final groups = state.attributeGroups;
    final selectedMap = state.selectedAttributes;

    // Resolve preview thumbnail: priority to any selected option with an image
    String previewUrl = '';
    for (final g in groups) {
      final selectedOptId = selectedMap[g.id];
      if (selectedOptId != null) {
        for (final opt in g.options) {
          if ((opt.id == selectedOptId || opt.label == selectedOptId) &&
              (opt.imageUrl ?? '').isNotEmpty) {
            previewUrl = opt.imageUrl!;
            break;
          }
        }
      }
      if (previewUrl.isNotEmpty) break;
    }
    if (previewUrl.isEmpty) {
      previewUrl = state.imageUrl.isNotEmpty
          ? state.imageUrl
          : (state.images.isNotEmpty ? state.images.first : '');
    }

    return Container(
      constraints: BoxConstraints(maxHeight: maxH),
      decoration: BoxDecoration(
        color: context.background,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.28),
            blurRadius: 32,
            offset: const Offset(0, -8),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag handle
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: 12, bottom: 8),
              width: 44,
              height: 4.5,
              decoration: BoxDecoration(
                color: context.mutedForeground.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(99),
              ),
            ),
          ),

          // Product Mini Summary Header
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Product / Variant Image Thumbnail with fallback icon
                Container(
                  width: 70,
                  height: 70,
                  decoration: BoxDecoration(
                    color: context.card,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: context.border.withValues(alpha: 0.55),
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: previewUrl.isNotEmpty
                      ? AppNetworkImage(
                          url: previewUrl,
                          fit: BoxFit.cover,
                          errorWidget: Container(
                            color: context.primary.withValues(alpha: 0.08),
                            alignment: Alignment.center,
                            child: Icon(
                              Icons.checkroom_rounded,
                              size: 28,
                              color: context.primary.withValues(alpha: 0.7),
                            ),
                          ),
                        )
                      : Container(
                          color: context.primary.withValues(alpha: 0.08),
                          alignment: Alignment.center,
                          child: Icon(
                            Icons.checkroom_rounded,
                            size: 28,
                            color: context.primary.withValues(alpha: 0.7),
                          ),
                        ),
                ),
                const SizedBox(width: 14),

                // Price and Current Selection Summary
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (state.brand.isNotEmpty)
                        Text(
                          state.brand,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: context.mutedForeground,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      const SizedBox(height: 2),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            AppMoneyUtils.riyal(state.unitPrice),
                            style: TextStyle(
                              color: context.foreground,
                              fontWeight: FontWeight.w900,
                              fontSize: 20,
                              height: 1.1,
                            ),
                          ),
                          if (state.hasDiscount) ...[
                            const SizedBox(width: 8),
                            Text(
                              AppMoneyUtils.riyal(state.price),
                              style: TextStyle(
                                color: context.mutedForeground,
                                decoration: TextDecoration.lineThrough,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 1.5,
                              ),
                              decoration: BoxDecoration(
                                color: context.destructive.withValues(
                                  alpha: 0.12,
                                ),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                '-${state.discount}%',
                                style: TextStyle(
                                  color: context.destructive,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        state.selectedOptionsSummary,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: context.primary,
                          fontWeight: FontWeight.w800,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),

                // Circular Close Button
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: IconButton.styleFrom(
                    backgroundColor: context.card,
                    shape: const CircleBorder(),
                  ),
                  icon: Icon(
                    Icons.close_rounded,
                    color: context.foreground,
                    size: 20,
                  ),
                ),
              ],
            ),
          ),

          const Divider(height: 1, thickness: 0.8),

          // Scrollable Dynamic Attributes
          Expanded(
            child: ListView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
              children: [
                if (groups.isEmpty)
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'لا توجد خصائص إضافية متاحة لهذا المنتج',
                        style: TextStyle(
                          color: context.mutedForeground,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.only(bottom: 18),
                    child: ProductAttributeSelector(
                      groups: groups,
                      selectedAttributes: selectedMap,
                      onSelect: (groupId, optId) {
                        HapticFeedback.selectionClick();
                        notifier.selectAttribute(groupId, optId);
                      },
                      isOptionCompatible: state.isOptionCompatible,
                      isOptionInStock: state.isOptionInStock,
                      hasSizeGuide: state.hasSizeGuide,
                      onSizeGuideTap: state.hasSizeGuide
                          ? () => ProductSizeGuideSheet.show(
                              context,
                              sizeGuide: state.sizeGuide,
                              currentSelectedSize: state.selectedSize,
                            )
                          : null,
                      groupSpacing: 18,
                    ),
                  ),

                const SizedBox(height: 4),

                // Quantity Stepper Section
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: context.card.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: context.border.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            Tk.productDetailsQty.tr,
                            style: TextStyle(
                              color: context.foreground,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            state.stockText,
                            style: TextStyle(
                              color: context.mutedForeground,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (state.purchaseLimitText != null &&
                              state.purchaseLimitText!.trim().isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              state.purchaseLimitText!,
                              style: TextStyle(
                                color: context.primary,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: context.background,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: context.border.withValues(alpha: 0.5),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _MiniQtyButton(
                              icon: Icons.remove_rounded,
                              isEnabled:
                                  state.quantity > state.minPurchaseQuantity,
                              onTap: notifier.decrementQuantity,
                            ),
                            Container(
                              constraints: const BoxConstraints(minWidth: 40),
                              alignment: Alignment.center,
                              child: Text(
                                '${state.quantity}',
                                style: TextStyle(
                                  color: context.foreground,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                            _MiniQtyButton(
                              icon: Icons.add_rounded,
                              isEnabled: state.maxAllowedQuantity == null
                                  ? true
                                  : state.quantity < state.maxAllowedQuantity!,
                              onTap: notifier.incrementQuantity,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),
              ],
            ),
          ),

          // Bottom Actions: Single Line Dual Action Guaranteed NO WRAP
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
              decoration: BoxDecoration(
                color: context.background,
                border: Border(
                  top: BorderSide(
                    color: context.border.withValues(alpha: 0.35),
                  ),
                ),
              ),
              child: Row(
                children: [
                  // Confirm Selection Button
                  Expanded(
                    flex: 4,
                    child: OutlinedButton(
                      onPressed: () {
                        HapticFeedback.mediumImpact();
                        Navigator.of(context).pop();
                      },
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        side: BorderSide(color: context.primary, width: 1.5),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        backgroundColor: context.primary.withValues(
                          alpha: 0.05,
                        ),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'تأكيد الاختيار',
                          style: TextStyle(
                            color: context.primary,
                            fontWeight: FontWeight.w900,
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),

                  // Add to Cart Button with Live Price
                  Expanded(
                    flex: 6,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        HapticFeedback.heavyImpact();
                        Navigator.of(context).pop();
                        notifier.addToCart(context);
                      },
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        backgroundColor: context.primary,
                        foregroundColor: context.primaryForeground,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: const Icon(
                        Icons.add_shopping_cart_rounded,
                        size: 18,
                      ),
                      label: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'أضف (\$${state.totalPriceText.replaceAll('.00', '')})',
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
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

class _MiniQtyButton extends StatelessWidget {
  final IconData icon;
  final bool isEnabled;
  final VoidCallback onTap;

  const _MiniQtyButton({
    required this.icon,
    this.isEnabled = true,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: isEnabled
          ? () {
              HapticFeedback.selectionClick();
              onTap();
            }
          : null,
      borderRadius: BorderRadius.circular(8),
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 150),
        opacity: isEnabled ? 1.0 : 0.35,
        child: Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: context.background,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: context.border.withValues(alpha: 0.35)),
          ),
          child: Icon(icon, size: 16, color: context.foreground),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';

class ProductPurchaseBar extends StatelessWidget {
  final String totalPriceText;
  final bool isOutOfStock;
  final VoidCallback onAdd;
  final VoidCallback onBuy;
  const ProductPurchaseBar({
    super.key,
    required this.totalPriceText,
    this.isOutOfStock = false,
    required this.onAdd,
    required this.onBuy,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: context.card,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: context.shadow.withValues(alpha: .08),
                    blurRadius: 24,
                    offset: const Offset(0, -3),
                  ),
                ],
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final price = Text(
                    totalPriceText,
                    style: TextStyle(
                      color: context.primary,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  );
                  final textScale =
                      MediaQuery.textScalerOf(context).scale(14) / 14;
                  final stacked =
                      constraints.maxWidth < 330 ||
                      textScale > 1.2 ||
                      totalPriceText.length > 16;
                  final add = FilledButton(
                    onPressed: isOutOfStock
                        ? null
                        : () {
                            HapticFeedback.mediumImpact();
                            onAdd();
                          },
                    style: FilledButton.styleFrom(
                      backgroundColor: context.primary,
                      foregroundColor: context.primaryForeground,
                      minimumSize: const Size(48, 48),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: Text(
                      isOutOfStock
                          ? 'غير متوفر'
                          : Tk.productDetailsAddToCart.tr,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  );
                  final buy = TextButton(
                    onPressed: isOutOfStock
                        ? null
                        : () {
                            HapticFeedback.lightImpact();
                            onBuy();
                          },
                    style: TextButton.styleFrom(
                      foregroundColor: context.primary,
                      backgroundColor: context.primary.withValues(alpha: .06),
                      minimumSize: const Size(48, 48),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: Text(
                      Tk.productDetailsBuyNow.tr,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  );
                  if (stacked) {
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        price,
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(flex: 2, child: add),
                            const SizedBox(width: 8),
                            Expanded(child: buy),
                          ],
                        ),
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Flexible(flex: 3, child: price),
                      const SizedBox(width: 12),
                      Expanded(flex: 4, child: add),
                      const SizedBox(width: 8),
                      Flexible(flex: 3, child: buy),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/utils/app_money_utils.dart';
import 'package:rwnaqk_frontend/modules/orders/widgets/order_details_section_card.dart';

class OrderDetailsSummaryCard extends StatelessWidget {
  final double subtotal;
  final double shippingFee;
  final double discountAmount;
  final double productDiscountAmount;
  final double total;

  const OrderDetailsSummaryCard({
    super.key,
    required this.subtotal,
    required this.shippingFee,
    this.discountAmount = 0.0,
    this.productDiscountAmount = 0.0,
    required this.total,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final accentColor = context.primary;
    final totalSavings = productDiscountAmount + discountAmount;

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
                  Icons.receipt_long_outlined,
                  size: 17,
                  color: accentColor,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  Tk.ordersDetailsSummary.tr,
                  style: TextStyle(
                    color: context.foreground,
                    fontWeight: FontWeight.w900,
                    fontSize: 14.5,
                    fontFamily: 'Cairo',
                  ),
                ),
              ),
              if (totalSavings > 0)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF10B981).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    'وفّرت ${AppMoneyUtils.riyal(totalSavings)}',
                    style: TextStyle(
                      color: isDark
                          ? const Color(0xFF34D399)
                          : const Color(0xFF059669),
                      fontWeight: FontWeight.w800,
                      fontSize: 10.5,
                      fontFamily: 'Cairo',
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          _SummaryRow(
            label: Tk.cartSubtotal.tr,
            value: AppMoneyUtils.riyal(subtotal),
            isDark: isDark,
          ),
          if (productDiscountAmount > 0) ...[
            const SizedBox(height: 8),
            _SummaryRow(
              label: 'خصم المنتجات',
              value: '- ${AppMoneyUtils.riyal(productDiscountAmount)}',
              isHighlight: true,
              isDark: isDark,
            ),
          ],
          if (discountAmount > 0) ...[
            const SizedBox(height: 8),
            _SummaryRow(
              label: 'خصم الكوبون',
              value: '- ${AppMoneyUtils.riyal(discountAmount)}',
              isHighlight: true,
              isDark: isDark,
            ),
          ],
          const SizedBox(height: 8),
          _SummaryRow(
            label: Tk.cartPaymentShipping.tr,
            value: shippingFee <= 0
                ? Tk.cartFree.tr
                : AppMoneyUtils.riyal(shippingFee),
            isHighlight: shippingFee <= 0,
            isDark: isDark,
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: isDark ? 0.14 : 0.06),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: accentColor.withValues(alpha: isDark ? 0.25 : 0.12),
              ),
            ),
            child: _SummaryRow(
              label: Tk.cartTotal.tr,
              value: AppMoneyUtils.riyal(total),
              emphasize: true,
              isDark: isDark,
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  final String label;
  final String value;
  final bool emphasize;
  final bool isHighlight;
  final bool isDark;

  const _SummaryRow({
    required this.label,
    required this.value,
    this.emphasize = false,
    this.isHighlight = false,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    Color labelColor;
    Color valueColor;

    if (emphasize) {
      labelColor = context.foreground;
      valueColor = context.primary;
    } else if (isHighlight) {
      labelColor = context.success;
      valueColor = context.success;
    } else {
      labelColor = context.mutedForeground;
      valueColor = context.foreground;
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            color: labelColor,
            fontWeight: emphasize
                ? FontWeight.w900
                : (isHighlight ? FontWeight.w800 : FontWeight.w700),
            fontSize: emphasize ? 14 : 12.5,
            fontFamily: 'Cairo',
          ),
        ),
        Text(
          value,
          style: TextStyle(
            color: valueColor,
            fontWeight: emphasize ? FontWeight.w900 : FontWeight.w800,
            fontSize: emphasize ? 16 : 13,
            fontFamily: 'Cairo',
          ),
        ),
      ],
    );
  }
}

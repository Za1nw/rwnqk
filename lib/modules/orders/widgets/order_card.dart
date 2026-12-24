import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/routing/app_nav.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/utils/app_date_utils.dart';
import 'package:rwnaqk_frontend/core/utils/app_money_utils.dart';
import 'package:rwnaqk_frontend/core/utils/app_order_utils.dart';
import 'package:rwnaqk_frontend/modules/orders/data/models/order_model.dart';
import 'package:rwnaqk_frontend/routes/app_routes.dart';

class OrderCard extends StatelessWidget {
  final OrderModel order;
  final VoidCallback onTap;

  const OrderCard({super.key, required this.order, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final id = order.id;
    final status = order.status;
    final total = order.total;
    final itemsCount = order.itemsCount;
    final createdAt = order.createdAt;
    final address = order.addressLine;

    // First item title preview
    final firstItemTitle =
        (order.details != null && order.details!.items.isNotEmpty)
        ? order.details!.items.first.title
        : null;

    final statusColor = _resolveStatusColor(status);
    final statusLabel = AppOrderUtils.statusLabel(status).tr;
    final statusIcon = AppOrderUtils.statusIcon(status);

    return Container(
      decoration: BoxDecoration(
        color: context.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.border, width: 1.1),
        boxShadow: isDark
            ? const []
            : [
                BoxShadow(
                  color: context.shadow.withValues(alpha: 0.04),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          splashColor: context.primary.withValues(alpha: 0.06),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // 1. Top Row: Order ID & Status Badge
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: context.primary.withValues(
                              alpha: isDark ? 0.14 : 0.10,
                            ),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.receipt_long_rounded,
                            color: context.primary,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                id,
                                style: TextStyle(
                                  color: context.foreground,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                  fontFamily: 'Cairo',
                                  letterSpacing: 0.2,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                AppDateUtils.formatYmd(createdAt),
                                style: TextStyle(
                                  color: context.mutedForeground,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 11.5,
                                  fontFamily: 'Cairo',
                                ),
                              ),
                            ],
                          ),
                        ),
                        _OrderStatusBadge(
                          label: statusLabel,
                          icon: statusIcon,
                          color: statusColor,
                          isDark: isDark,
                        ),
                      ],
                    ),

                    const SizedBox(height: 12),

                    // 2. Product Items Preview (if present)
                    if (firstItemTitle != null) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: context.background,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: context.border),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.inventory_2_outlined,
                              size: 15,
                              color: context.primary,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                itemsCount > 1
                                    ? '$firstItemTitle + ${itemsCount - 1} منتجات أخرى'
                                    : firstItemTitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: context.foreground,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                  fontFamily: 'Cairo',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],

                    if (order.effectiveReceiptStatus == 'rejected' ||
                        order.effectiveReceiptStatus == 'awaiting_upload' ||
                        order.effectiveReceiptStatus == 'pending_review') ...[
                      Builder(
                        builder: (context) {
                          final isRejected =
                              order.effectiveReceiptStatus == 'rejected';
                          final isPendingReview =
                              order.effectiveReceiptStatus == 'pending_review';
                          final accentColor = isRejected
                              ? const Color(0xFFDC2626)
                              : const Color(0xFFD97706);
                          final hasReason =
                              isRejected &&
                              (order.effectiveReceiptRejectionReason
                                      ?.trim()
                                      .isNotEmpty ??
                                  false);

                          return Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: accentColor.withValues(
                                alpha: isDark ? 0.16 : 0.08,
                              ),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: accentColor.withValues(alpha: 0.24),
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  isRejected
                                      ? Icons.error_outline_rounded
                                      : Icons.receipt_long_outlined,
                                  size: 14,
                                  color: accentColor,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  isRejected
                                      ? Tk.ordersReceiptRejectedTitle.tr
                                      : isPendingReview
                                      ? 'الإيصال قيد المراجعة'
                                      : Tk.ordersReceiptAwaitingTitle.tr,
                                  style: TextStyle(
                                    color: accentColor,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 11,
                                    fontFamily: 'Cairo',
                                  ),
                                ),
                                if (hasReason) ...[
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 5,
                                    ),
                                    child: Text(
                                      '•',
                                      style: TextStyle(
                                        color: accentColor.withValues(
                                          alpha: 0.7,
                                        ),
                                        fontSize: 11,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: Text(
                                      Tk.ordersReceiptRejectionReason.trParams({
                                        'reason': order
                                            .effectiveReceiptRejectionReason!,
                                      }),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: context.mutedForeground,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        fontFamily: 'Cairo',
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 10),
                    ],
                    // 3. Address Info (if available)
                    if ((address ?? '').trim().isNotEmpty) ...[
                      Row(
                        children: [
                          Icon(
                            Icons.location_on_outlined,
                            size: 15,
                            color: context.primary.withValues(alpha: 0.8),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              address!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: context.mutedForeground,
                                fontWeight: FontWeight.w600,
                                fontSize: 11.5,
                                fontFamily: 'Cairo',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                    ],
                  ],
                ),

                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Divider line
                    Divider(height: 1, color: context.border),

                    const SizedBox(height: 12),

                    // 4. Bottom Row: Total & Action Buttons
                    SizedBox(
                      width: double.infinity,
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          // Total Amount in Yemeni Rial
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'الإجمالي',
                                style: TextStyle(
                                  color: context.mutedForeground,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  fontFamily: 'Cairo',
                                ),
                              ),
                              Text(
                                AppMoneyUtils.riyal(total),
                                style: TextStyle(
                                  color: context.primary,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                  fontFamily: 'Cairo',
                                ),
                              ),
                            ],
                          ),

                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // Action: Details Button
                              InkWell(
                                onTap: onTap,
                                borderRadius: BorderRadius.circular(10),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 11,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: context.muted,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: context.border),
                                  ),
                                  child: Text(
                                    Tk.ordersDetailsTitle.tr,
                                    style: TextStyle(
                                      color: context.foreground,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 11.5,
                                      fontFamily: 'Cairo',
                                    ),
                                  ),
                                ),
                              ),

                              if (!const {
                                'delivered',
                                'cancelled',
                                'canceled',
                                'returned',
                              }.contains(status.trim().toLowerCase())) ...[
                                const SizedBox(width: 8),
                                InkWell(
                                  onTap: () => AppNav.toNamed(
                                    AppRoutes.orderTracking,
                                    arguments: order,
                                  ),
                                  borderRadius: BorderRadius.circular(10),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: context.primary,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.local_shipping_outlined,
                                          size: 14,
                                          color: context.primaryForeground,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          'تتبع الطلب',
                                          style: TextStyle(
                                            color: context.primaryForeground,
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
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Color _resolveStatusColor(String status) {
    switch (status) {
      case 'delivered':
        return const Color(0xFF10B981); // Emerald green
      case 'shipped':
        return const Color(0xFF0284C7); // Sky blue
      case 'pending':
        return const Color(0xFFF59E0B); // Amber gold
      case 'canceled':
        return const Color(0xFFEF4444); // Red
      default:
        return const Color(0xFF8B5CF6);
    }
  }
}

class _OrderStatusBadge extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final bool isDark;

  const _OrderStatusBadge({
    required this.label,
    required this.icon,
    required this.color,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: isDark ? 0.22 : 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: color.withValues(alpha: isDark ? 0.50 : 0.30),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w700,
              fontSize: 11,
              fontFamily: 'Cairo',
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }
}

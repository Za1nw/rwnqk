import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/routing/app_nav.dart';
import 'package:rwnaqk_frontend/core/theme/app_text_theme.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/routes/app_routes.dart';

/// مركز متابعة الطلبات والشحنات القياسي للمتاجر الإلكترونية العالمية
/// يوفر وصولاً مباشراً وفورياً للمراحل الأربع للطلبات (قيد الانتظار، التجهيز، في الطريق، التقييم)
class EcommerceOrdersHub extends StatelessWidget {
  final int totalOrders;
  final int pendingCount;
  final int processingCount;
  final int shippingCount;
  final int reviewCount;
  final VoidCallback? onAllOrders;

  const EcommerceOrdersHub({
    super.key,
    required this.totalOrders,
    this.pendingCount = 0,
    this.processingCount = 0,
    this.shippingCount = 0,
    this.reviewCount = 0,
    this.onAllOrders,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      decoration: BoxDecoration(
        color: context.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: context.border,
          width: 1.0,
        ),
        boxShadow: isDark
            ? const []
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
      child: Column(
        children: [
          // شريط العنوان العلوي مع زر "عرض كافة الطلبات"
          InkWell(
            onTap: onAllOrders ?? () => AppNav.toNamed(AppRoutes.orders),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
              child: Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: context.muted,
                    ),
                    child: Center(
                      child: Icon(
                        Icons.receipt_long_rounded,
                        size: 17,
                        color: context.primary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      Tk.settingsOrders.tr,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextTheme.cairo(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: context.foreground,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        totalOrders > 0
                            ? 'عرض الكل ($totalOrders)'
                            : 'عرض كافة الطلبات',
                        style: AppTextTheme.cairo(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: context.primary,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        Icons.arrow_back_ios_new_rounded,
                        size: 11,
                        color: context.primary,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          Divider(
            height: 1,
            thickness: 0.8,
            indent: 14,
            endIndent: 14,
            color: context.border.withValues(alpha: 0.6),
          ),

          // المراحل الأربع القياسية للطلبات في التجارة الإلكترونية
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
            child: Row(
              children: [
                Expanded(
                  child: _OrderStatusItem(
                    icon: Icons.hourglass_top_rounded,
                    label: 'قيد الانتظار',
                    badgeCount: pendingCount,
                    onTap: () => AppNav.toNamed(AppRoutes.orders),
                  ),
                ),
                Expanded(
                  child: _OrderStatusItem(
                    icon: Icons.inventory_2_outlined,
                    label: 'قيد التجهيز',
                    badgeCount: processingCount,
                    onTap: () => AppNav.toNamed(AppRoutes.orders),
                  ),
                ),
                Expanded(
                  child: _OrderStatusItem(
                    icon: Icons.local_shipping_outlined,
                    label: 'في الطريق',
                    badgeCount: shippingCount,
                    isHighlighted: shippingCount > 0,
                    onTap: () => AppNav.toNamed(AppRoutes.orders),
                  ),
                ),
                Expanded(
                  child: _OrderStatusItem(
                    icon: Icons.rate_review_outlined,
                    label: 'بانتظار التقييم',
                    badgeCount: reviewCount,
                    onTap: () => AppNav.toNamed(AppRoutes.orders),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OrderStatusItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final int badgeCount;
  final bool isHighlighted;
  final VoidCallback onTap;

  const _OrderStatusItem({
    required this.icon,
    required this.label,
    this.badgeCount = 0,
    this.isHighlighted = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = isHighlighted ? context.primary : context.foreground;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isHighlighted
                        ? context.primary.withValues(alpha: 0.14)
                        : context.muted,
                    border: Border.all(
                      color: isHighlighted
                          ? context.primary.withValues(alpha: 0.35)
                          : Colors.transparent,
                      width: 1,
                    ),
                  ),
                  child: Center(child: Icon(icon, size: 21, color: color)),
                ),
                if (badgeCount > 0)
                  PositionedDirectional(
                    end: -2,
                    top: -2,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: context.primary,
                        shape: BoxShape.circle,
                        border: Border.all(color: context.card, width: 1.5),
                      ),
                      constraints: const BoxConstraints(
                        minWidth: 18,
                        minHeight: 18,
                      ),
                      child: Center(
                        child: Text(
                          '$badgeCount',
                          style: TextStyle(
                            color: context.primaryForeground,
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            height: 1,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextTheme.cairo(
                fontSize: 11.5,
                fontWeight: isHighlighted ? FontWeight.w800 : FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

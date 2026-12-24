import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/theme/app_text_theme.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/utils/app_money_utils.dart';
import 'package:rwnaqk_frontend/modules/customer/data/models/shipping_address.dart';

/// بطاقة عرض عنوان الشحن والتوصيل الفاخرة العصرية
class AddressCard extends StatelessWidget {
  final ShippingAddress address;
  final VoidCallback onSetDefault;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const AddressCard({
    super.key,
    required this.address,
    required this.onSetDefault,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final isDefault = address.isDefault;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: context.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDefault
              ? context.primary.withValues(alpha: 0.45)
              : context.border,
          width: isDefault ? 1.2 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. رأس البطاقة: الأيقونة، اسم المدينة، التصنيف وشارة الافتراضي
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
            child: Row(
              children: [
                // أيقونة نوع العنوان (المنزل، العمل، أو موقع عام)
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: isDefault
                        ? context.primary.withValues(alpha: 0.12)
                        : context.muted,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(
                    _getLabelIcon(address.label),
                    size: 21,
                    color: isDefault ? context.primary : context.foreground,
                  ),
                ),
                const SizedBox(width: 12),

                // اسم المدينة والتصنيف والمديرية
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              address.city.isNotEmpty
                                  ? '${address.city}، ${address.country}'
                                  : address.country,
                              style: AppTextTheme.cairo(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w900,
                                color: context.foreground,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (address.label != null &&
                              address.label!.trim().isNotEmpty) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: context.muted,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                address.label!.trim(),
                                style: AppTextTheme.cairo(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: context.primary,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (address.postcode.trim().isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          'المديرية: ${address.postcode.trim()}',
                          style: AppTextTheme.cairo(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: context.mutedForeground,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ],
                  ),
                ),

                // شارة العنوان الافتراضي
                if (isDefault)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: context.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: context.primary.withValues(alpha: 0.35),
                        width: 0.8,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.star_rounded,
                          size: 13,
                          color: context.primary,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          'الافتراضي',
                          style: AppTextTheme.cairo(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: context.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),

          // 2. تفاصيل العنوان المكتوب
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Text(
              address.address,
              style: AppTextTheme.cairo(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: context.foreground.withValues(alpha: 0.85),
                height: 1.45,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),

          const SizedBox(height: 8),

          // 3. شريط الشارات الذكية (تغطية جغرافية، موقع GPS، شريحة توصيل)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (address.latitude != null && address.longitude != null)
                  _buildGpsBadge(context),

                _buildCoverageBadge(context, address),

                if (address.deliveryTier != null)
                  _buildDeliveryTierBadge(context, address.deliveryTier!),
              ],
            ),
          ),

          // 4. بيانات المستلم ورقم الهاتف (إن وُجدت)
          if ((address.contactName != null &&
                  address.contactName!.trim().isNotEmpty) ||
              (address.phone != null && address.phone!.trim().isNotEmpty)) ...[
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: context.muted.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.person_outline_rounded,
                      size: 13.5,
                      color: context.mutedForeground,
                    ),
                    const SizedBox(width: 5),
                    if (address.contactName != null &&
                        address.contactName!.trim().isNotEmpty)
                      Flexible(
                        child: Text(
                          address.contactName!.trim(),
                          style: AppTextTheme.cairo(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: context.foreground,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    if (address.contactName != null &&
                        address.contactName!.trim().isNotEmpty &&
                        address.phone != null &&
                        address.phone!.trim().isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Text(
                          '•',
                          style: TextStyle(
                            color: context.mutedForeground,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    if (address.phone != null &&
                        address.phone!.trim().isNotEmpty) ...[
                      Icon(
                        Icons.phone_outlined,
                        size: 12,
                        color: context.mutedForeground,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        address.phone!.trim(),
                        textDirection: TextDirection.ltr,
                        style: AppTextTheme.cairo(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: context.foreground.withValues(alpha: 0.85),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],

          const SizedBox(height: 10),
          Divider(
            height: 1,
            thickness: 0.8,
            color: context.border.withValues(alpha: 0.6),
          ),

          // 5. شريط الإجراءات السفلي (التعيين كافتراضي، التعديل، الحذف)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                if (!isDefault)
                  InkWell(
                    onTap: onSetDefault,
                    borderRadius: BorderRadius.circular(10),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 4,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.check_circle_outline_rounded,
                            size: 16,
                            color: context.primary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'تعيين كافتراضي',
                            style: AppTextTheme.cairo(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: context.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.verified_rounded,
                        size: 14,
                        color: context.primary,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'العنوان المعتمد لطلباتك',
                        style: AppTextTheme.cairo(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: context.primary,
                        ),
                      ),
                    ],
                  ),

                const Spacer(),

                _ActionButton(
                  icon: Icons.edit_outlined,
                  tooltip: Tk.commonEdit.tr,
                  onTap: onEdit,
                ),
                const SizedBox(width: 6),

                _ActionButton(
                  icon: Icons.delete_outline_rounded,
                  tooltip: Tk.commonDelete.tr,
                  isDestructive: true,
                  onTap: onDelete,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// أيقونة تمييز نوع العنوان تلقائياً
  IconData _getLabelIcon(String? label) {
    final l = (label ?? '').trim().toLowerCase();
    if (l.contains('منزل') || l.contains('بيت') || l.contains('home')) {
      return Icons.home_rounded;
    } else if (l.contains('عمل') || l.contains('مكتب') || l.contains('work') || l.contains('office')) {
      return Icons.business_center_rounded;
    } else if (l.contains('استراحة') || l.contains('شاليه')) {
      return Icons.weekend_rounded;
    }
    return Icons.location_on_rounded;
  }

  /// شارة حالة التغطية الجغرافية المستلمة من السيرفر
  Widget _buildCoverageBadge(BuildContext context, ShippingAddress address) {
    final isOutOfCoverage =
        !address.isServiceable || address.coverageStatus == 'out_of_coverage';
    final isFullCoverage = address.coverageStatus == 'in_district';

    final Color accent;
    final IconData icon;
    final String text;

    if (isOutOfCoverage) {
      accent = const Color(0xFFEF4444);
      icon = Icons.cancel_outlined;
      text = 'خارج التغطية';
    } else if (isFullCoverage) {
      accent = context.success;
      icon = Icons.check_circle_outline_rounded;
      text = 'تغطية كاملة';
    } else {
      accent = context.warning;
      icon = Icons.info_outline_rounded;
      text = 'تغطية بالمحافظة';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: accent.withValues(alpha: 0.3), width: 0.7),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11.5, color: accent),
          const SizedBox(width: 4),
          Text(
            text,
            style: AppTextTheme.cairo(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: accent,
            ),
          ),
        ],
      ),
    );
  }

  /// شارة تثبيت الموقع الدقيق عبر الـ GPS
  Widget _buildGpsBadge(BuildContext context) {
    final accent = context.success;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: accent.withValues(alpha: 0.3), width: 0.7),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.location_searching_rounded,
            size: 11,
            color: accent,
          ),
          const SizedBox(width: 4),
          Text(
            'موقع دقيق (GPS)',
            style: AppTextTheme.cairo(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: accent,
            ),
          ),
        ],
      ),
    );
  }

  /// شارة شريحة التوصيل ورسومها
  Widget _buildDeliveryTierBadge(
    BuildContext context,
    Map<String, dynamic> tier,
  ) {
    final name = tier['name']?.toString() ?? 'شريحة التوصيل';
    final rawPrice = tier['price'];
    final priceNum = rawPrice != null ? num.tryParse(rawPrice.toString()) : null;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: context.muted,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: context.border, width: 0.7),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.local_shipping_outlined,
            size: 12,
            color: context.primary,
          ),
          const SizedBox(width: 4),
          Text(
            name,
            style: AppTextTheme.cairo(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: context.foreground,
            ),
          ),
          if (priceNum != null) ...[
            const SizedBox(width: 4),
            Text(
              '• ${AppMoneyUtils.riyal(priceNum)}',
              style: AppTextTheme.cairo(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                color: context.primary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// زر إجراء مدمج وناعم بتصميم دائري مريح
class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final bool isDestructive;
  final VoidCallback onTap;

  const _ActionButton({
    required this.icon,
    required this.tooltip,
    this.isDestructive = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    const destructiveRed = Color(0xFFEF4444);
    final bgColor = isDestructive
        ? destructiveRed.withValues(alpha: 0.12)
        : context.muted;
    final iconColor = isDestructive ? destructiveRed : context.foreground;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isDestructive
                  ? destructiveRed.withValues(alpha: 0.28)
                  : context.border,
              width: 0.7,
            ),
          ),
          child: Icon(
            icon,
            size: 16.5,
            color: iconColor,
          ),
        ),
      ),
    );
  }
}

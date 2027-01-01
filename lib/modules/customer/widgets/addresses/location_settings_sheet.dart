import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/theme/app_text_theme.dart';
import 'package:rwnaqk_frontend/core/widgets/app_button.dart';

/// نوع المشكلة التي تمنع التقاط موقع العميل تلقائياً
enum LocationIssueType {
  /// خدمة الموقع (GPS) مطفأة على مستوى الجهاز
  serviceDisabled,

  /// إذن الموقع مرفوض بشكل دائم على مستوى التطبيق
  permissionDeniedForever,
}

/// نافذة سفلية مبسطة تساعد العميل على تشغيل GPS أو فتح إعدادات الإذن بنقرة واحدة.
/// تُعيد `true` إذا ضغط العميل على زر فتح الإعدادات، و`false` إذا ألغى أو أغلق النافذة.
Future<bool> showLocationSettingsSheet(
  BuildContext context, {
  required LocationIssueType issue,
}) async {
  final opened = await showModalBottomSheet<bool>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (ctx) => _LocationSettingsSheetContent(issue: issue),
  );
  return opened ?? false;
}

class _LocationSettingsSheetContent extends StatelessWidget {
  final LocationIssueType issue;

  const _LocationSettingsSheetContent({required this.issue});

  @override
  Widget build(BuildContext context) {
    final isServiceOff = issue == LocationIssueType.serviceDisabled;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accentColor = isServiceOff
        ? (isDark ? AppColors.warningDark : AppColors.warning)
        : (isDark ? AppColors.errorDark : AppColors.error);

    final title = isServiceOff
        ? 'تشغيل خدمة الموقع (GPS)'
        : 'السماح بالوصول إلى الموقع';
    final description = isServiceOff
        ? 'لتحديد موقعك بدقة على الخريطة، اضغط على الزر بالأسفل لفتح إعدادات الموقع وتشغيل GPS، ثم ارجع للتطبيق وسيتم التقاط موقعك تلقائياً.'
        : 'تم تعطيل إذن الموقع لهذا التطبيق. اضغط بالأسفل لفتح الإعدادات والسماح بالوصول إلى الموقع، ثم ارجع للتطبيق.';
    final buttonLabel = isServiceOff
        ? 'فتح إعدادات الموقع'
        : 'فتح إعدادات التطبيق';

    return SafeArea(
      top: false,
      child: Container(
        decoration: BoxDecoration(
          color: context.card,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border(top: BorderSide(color: context.border)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 18),
                decoration: BoxDecoration(
                  color: context.border,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            Center(
              child: Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isServiceOff
                      ? Icons.location_off_rounded
                      : Icons.location_disabled_rounded,
                  color: accentColor,
                  size: 30,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: AppTextTheme.cairo(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: context.foreground,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              description,
              textAlign: TextAlign.center,
              style: AppTextTheme.cairo(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: context.mutedForeground,
                height: 1.55,
              ),
            ),
            const SizedBox(height: 20),
            AppButton(
              text: buttonLabel,
              icon: Icons.settings_rounded,
              height: 48,
              onPressed: () => Navigator.of(context).pop(true),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(
                'لاحقاً، سأحدد يدوياً على الخريطة',
                style: AppTextTheme.cairo(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: context.mutedForeground,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

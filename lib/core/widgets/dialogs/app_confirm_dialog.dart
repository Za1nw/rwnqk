import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/routing/app_nav.dart';
import 'package:rwnaqk_frontend/core/theme/app_text_theme.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/widgets/app_button.dart';

/// نافذة تأكيد موحدة للحذف والخروج والعمليات الحساسة.
class AppConfirmDialog extends StatelessWidget {
  final String title;
  final String message;
  final String? confirmLabel;
  final String? cancelLabel;
  final IconData icon;
  final Color? iconColor;
  final bool isDestructive;

  const AppConfirmDialog({
    super.key,
    required this.title,
    required this.message,
    this.confirmLabel,
    this.cancelLabel,
    this.icon = Icons.warning_amber_rounded,
    this.iconColor,
    this.isDestructive = false,
  });

  static Future<bool?> show({
    required String title,
    required String message,
    String? confirmLabel,
    String? cancelLabel,
    IconData icon = Icons.warning_amber_rounded,
    Color? iconColor,
    bool isDestructive = false,
  }) {
    return AppNav.dialog<bool>(
      child: AppConfirmDialog(
        title: title,
        message: message,
        confirmLabel: confirmLabel,
        cancelLabel: cancelLabel,
        icon: icon,
        iconColor: iconColor,
        isDestructive: isDestructive,
      ),
      barrierDismissible: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const destructiveRed = Color(0xFFEF4444);
    final accent =
        iconColor ?? (isDestructive ? destructiveRed : context.primary);
    final cardColor = context.card;
    final borderColor = context.border;
    final textColor = context.foreground;
    final mutedColor = context.mutedForeground;

    return Dialog(
      elevation: 0,
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: borderColor),
            boxShadow: isDark
                ? const []
                : [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.10),
                      blurRadius: 20,
                      offset: const Offset(0, 10),
                    ),
                  ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: isDark ? 0.14 : 0.08),
                      borderRadius: BorderRadius.circular(15),
                      border: Border.all(
                        color: accent.withValues(alpha: isDark ? 0.26 : 0.16),
                      ),
                    ),
                    child: Icon(icon, color: accent, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      title.tr,
                      style: AppTextTheme.cairo(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: textColor,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: Tk.commonCancel.tr,
                    onPressed: () => AppNav.back(false),
                    visualDensity: VisualDensity.compact,
                    icon: Icon(Icons.close_rounded, color: mutedColor),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  message.tr,
                  textAlign: TextAlign.start,
                  style: AppTextTheme.cairo(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: mutedColor,
                    height: 1.65,
                  ),
                ),
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => AppNav.back(false),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                        side: BorderSide(color: borderColor),
                        foregroundColor: mutedColor,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: Text(
                        (cancelLabel ?? Tk.commonCancel).tr,
                        style: AppTextTheme.cairo(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: mutedColor,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: AppButton(
                      text: (confirmLabel ?? Tk.commonYes).tr,
                      backgroundColor: isDestructive ? destructiveRed : null,
                      foregroundColor: isDestructive ? Colors.white : null,
                      height: 48,
                      borderRadius: 14,
                      onPressed: () => AppNav.back(true),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

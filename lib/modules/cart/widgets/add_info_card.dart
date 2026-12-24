import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/widgets/common/app_action_icon_button.dart';

/// كرت يظهر عندما لا توجد بيانات (مثل عدم وجود عنوان شحن)
/// يعرض زر (+) لإضافة البيانات.
class AddInfoCard extends StatelessWidget {
  /// عنوان القسم (مثال: Shipping Address)
  final String title;

  /// يتم استدعاؤه عند الضغط على زر الإضافة
  final VoidCallback? onAdd;

  /// نص مساعد اختياري
  final String? hint;

  const AddInfoCard({
    super.key,
    required this.title,
    required this.onAdd,
    this.hint,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;

    return Container(
      decoration: BoxDecoration(
        color: context.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: context.border,
          width: 1.1,
        ),
        boxShadow: isDark
            ? const []
            : [
                BoxShadow(
                  color: context.shadow.withValues(alpha: 0.04),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 14, 12),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: context.primary.withValues(
                  alpha: isDark ? 0.12 : 0.08,
                ),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.add_location_alt_rounded,
                size: 20,
                color: context.primary,
              ),
            ),

            const SizedBox(width: 12),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: context.foreground,
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                      fontFamily: 'Cairo',
                    ),
                  ),
                  if (hint != null && hint!.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      hint!,
                      style: TextStyle(
                        color: context.mutedForeground,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                        fontFamily: 'Cairo',
                      ),
                    ),
                  ],
                ],
              ),
            ),

            if (onAdd != null)
              AppActionIconButton(
                icon: Icons.add_rounded,
                onTap: onAdd!,
                size: 34,
                iconSize: 20,
                radius: 10,
              ),
          ],
        ),
      ),
    );
  }
}

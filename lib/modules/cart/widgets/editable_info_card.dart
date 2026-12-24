import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/widgets/common/app_action_icon_button.dart';

class EditableInfoCard extends StatelessWidget {
  final String title;
  final List<String> lines;
  final int maxLines;
  final String? contactPhone;
  final String? contactPhoneHint;
  final String? actionLabel;

  final VoidCallback? onEdit;
  final IconData editIcon;

  const EditableInfoCard({
    super.key,
    required this.title,
    required this.lines,
    this.maxLines = 2,
    this.contactPhone,
    this.contactPhoneHint,
    this.actionLabel,
    this.onEdit,
    this.editIcon = Icons.edit_location_alt_rounded,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final hasLines = lines.any((e) => e.trim().isNotEmpty);
    final normalizedPhone = (contactPhone ?? '').trim();
    final hasPhone = normalizedPhone.isNotEmpty;
    final phoneHint = (contactPhoneHint ?? '').trim();
    final hasActionLabel = (actionLabel ?? '').trim().isNotEmpty;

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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: context.primary.withValues(
                      alpha: isDark ? 0.12 : 0.08,
                    ),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.location_on_rounded,
                    size: 18,
                    color: context.primary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: context.foreground,
                      fontWeight: FontWeight.w800,
                      fontSize: 13.5,
                      fontFamily: 'Cairo',
                      height: 1.15,
                    ),
                  ),
                ),
                if (onEdit != null) ...[
                  const SizedBox(width: 8),
                  if (hasActionLabel)
                    TextButton.icon(
                      onPressed: onEdit,
                      style: TextButton.styleFrom(
                        foregroundColor: context.primary,
                        backgroundColor: context.primary.withValues(
                          alpha: isDark ? 0.14 : 0.08,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      icon: Icon(editIcon, size: 15),
                      label: Text(
                        actionLabel!.trim(),
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 11.5,
                          fontFamily: 'Cairo',
                        ),
                      ),
                    )
                  else
                    AppActionIconButton(
                      icon: editIcon,
                      onTap: onEdit,
                      size: 34,
                      iconSize: 18,
                      radius: 10,
                    ),
                ],
              ],
            ),
            if (hasLines) ...[
              const SizedBox(height: 8),
              ...lines
                  .where((e) => e.trim().isNotEmpty)
                  .map(
                    (t) => Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: Text(
                        t,
                        maxLines: maxLines,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: context.mutedForeground,
                          fontWeight: FontWeight.w600,
                          fontSize: 12.2,
                          fontFamily: 'Cairo',
                          height: 1.35,
                        ),
                      ),
                    ),
                  ),
            ],
            if (hasPhone) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: context.background,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: context.border),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.phone_outlined,
                      size: 15,
                      color: context.primary,
                    ),
                    const SizedBox(width: 6),
                    if (phoneHint.isNotEmpty) ...[
                      Text(
                        '$phoneHint:',
                        style: TextStyle(
                          color: context.mutedForeground,
                          fontWeight: FontWeight.w700,
                          fontSize: 11.5,
                          fontFamily: 'Cairo',
                        ),
                      ),
                      const SizedBox(width: 6),
                    ],
                    Expanded(
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            normalizedPhone,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: context.foreground,
                              fontWeight: FontWeight.w800,
                              fontSize: 12.5,
                              fontFamily: 'Cairo',
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

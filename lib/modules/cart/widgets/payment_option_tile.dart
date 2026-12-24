import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';

class PaymentOptionTile extends StatelessWidget {
  final bool selected;
  final String title;
  final String subtitle;
  final IconData leadingIcon;
  final VoidCallback onTap;
  final bool enabled;
  final String? disabledReason;

  const PaymentOptionTile({
    super.key,
    required this.selected,
    required this.title,
    required this.subtitle,
    required this.leadingIcon,
    required this.onTap,
    this.enabled = true,
    this.disabledReason,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final compact = c.maxWidth < 360;

        final accent = context.primary;
        final bg = !enabled
            ? context.muted.withValues(alpha: context.isDark ? .14 : .25)
            : selected
            ? accent.withValues(alpha: context.isDark ? .12 : .07)
            : context.card;

        final borderColor = !enabled
            ? context.border.withValues(alpha: .22)
            : selected
            ? accent
            : context.border;

        final effectiveSubtitle =
            (!enabled &&
                disabledReason != null &&
                disabledReason!.trim().isNotEmpty)
            ? disabledReason!.trim()
            : subtitle;

        return Opacity(
          opacity: enabled ? 1.0 : 0.62,
          child: InkWell(
            onTap: enabled ? onTap : null,
            borderRadius: BorderRadius.circular(14),
            child: Container(
              padding: EdgeInsetsDirectional.fromSTEB(
                compact ? 12 : 14,
                compact ? 10 : 12,
                compact ? 12 : 14,
                compact ? 10 : 12,
              ),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: borderColor),
                boxShadow: context.isDark
                    ? const []
                    : [
                        BoxShadow(
                          color: context.shadow.withValues(alpha: .04),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
              ),
              child: Row(
                children: [
                  _RadioLike(
                    selected: selected && enabled,
                    size: compact ? 20 : 22,
                  ),
                  const SizedBox(width: 10),
                  Container(
                    width: compact ? 32 : 34,
                    height: compact ? 32 : 34,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: selected && enabled
                          ? accent.withValues(alpha: context.isDark ? .18 : .12)
                          : context.muted.withValues(
                              alpha: context.isDark ? .22 : .45,
                            ),
                      border: Border.all(
                        color: selected && enabled
                            ? accent.withValues(alpha: .35)
                            : context.border.withValues(alpha: .35),
                      ),
                    ),
                    child: Icon(
                      leadingIcon,
                      size: compact ? 18 : 19,
                      color: selected && enabled
                          ? accent
                          : context.mutedForeground,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: context.foreground,
                            fontWeight: FontWeight.w900,
                            fontSize: compact ? 13.5 : 14.5,
                            height: 1.05,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          effectiveSubtitle,
                          maxLines: enabled ? 1 : 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: enabled
                                ? context.mutedForeground
                                : context.warning,
                            fontWeight: FontWeight.w600,
                            fontSize: compact ? 11.5 : 12.0,
                            height: 1.15,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _RadioLike extends StatelessWidget {
  final bool selected;
  final double size;

  const _RadioLike({required this.selected, required this.size});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: selected
              ? context.primary
              : context.border.withValues(alpha: .55),
          width: 2,
        ),
      ),
      child: Center(
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          width: selected ? size * .52 : 0,
          height: selected ? size * .52 : 0,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: context.primary,
          ),
        ),
      ),
    );
  }
}

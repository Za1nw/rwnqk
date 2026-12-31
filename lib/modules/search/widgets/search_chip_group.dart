import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';

enum SearchChipVariant { history, recommendation }

class SearchChipGroup extends StatelessWidget {
  final List<String> items;
  final ValueChanged<String> onTap;
  final ValueChanged<String>? onRemove;
  final SearchChipVariant variant;

  const SearchChipGroup({
    super.key,
    required this.items,
    required this.onTap,
    this.onRemove,
    this.variant = SearchChipVariant.history,
  });

  @override
  Widget build(BuildContext context) {
    final isRecommendation = variant == SearchChipVariant.recommendation;
    final bgColor = isRecommendation
        ? context.primary.withValues(alpha: context.isDark ? 0.14 : 0.06)
        : context.card;
    final borderColor = isRecommendation
        ? context.primary.withValues(alpha: context.isDark ? 0.28 : 0.18)
        : context.border;
    final textColor = isRecommendation ? context.primary : context.foreground;
    final iconColor = isRecommendation
        ? (context.isDark ? context.primary : BrandColors.gold)
        : context.mutedForeground;
    final icon = isRecommendation
        ? Icons.local_fire_department_rounded
        : Icons.history_rounded;

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxChipWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width - 60;

        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: items.map((t) {
            return ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxChipWidth),
              child: Material(
                color: bgColor,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(color: borderColor),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => onTap(t),
                  child: Padding(
                    padding: EdgeInsetsDirectional.fromSTEB(
                      12,
                      8,
                      onRemove != null ? 8 : 12,
                      8,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(icon, size: 16, color: iconColor),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            t,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: textColor,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        if (onRemove != null) ...[
                          const SizedBox(width: 6),
                          InkWell(
                            borderRadius: BorderRadius.circular(999),
                            onTap: () => onRemove!(t),
                            child: Padding(
                              padding: const EdgeInsets.all(2),
                              child: Icon(
                                Icons.close_rounded,
                                size: 14,
                                color: context.mutedForeground,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }
}

import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/filter_facets_model.dart';

/// شريط الفئات التفاعلي في شاشة المنتجات:
/// - يعرض زر «رجوع» عند الدخول تحت فئة تحتوي على فئات فرعية.
/// - يعرض زر «الكل» دائماً (يكون ملوّناً عند عدم اختيار فئة نهائية، وينتقل اللون للفئة المختارة عند اختيار فئة نهائية).
/// - يدعم تبديل الفئات الفرعية والتزامن المباشر مع نافذة التصفية (Bottom Sheet).
class ListingSubcategoriesBar extends StatelessWidget {
  final List<CategoryFacetItem> categories;
  final ValueChanged<CategoryFacetItem> onSelect;
  final VoidCallback? onSelectAll;
  final VoidCallback? onBack;
  final bool showAllPill;
  final bool showBackButton;
  final bool isLoading;
  final int? selectedCategoryId;
  final Set<int> selectedCategoryIds;

  const ListingSubcategoriesBar({
    super.key,
    required this.categories,
    required this.onSelect,
    this.onSelectAll,
    this.onBack,
    this.showAllPill = true,
    this.showBackButton = false,
    this.isLoading = false,
    this.selectedCategoryId,
    this.selectedCategoryIds = const <int>{},
  });

  IconData _iconForCategory(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('فساتين') || lower.contains('ملابس') || lower.contains('dress')) {
      return Icons.checkroom_rounded;
    }
    if (lower.contains('أحذية') || lower.contains('احذية') || lower.contains('shoe')) {
      return Icons.hiking_rounded;
    }
    if (lower.contains('حقائب') || lower.contains('شنط') || lower.contains('bag')) {
      return Icons.shopping_bag_rounded;
    }
    if (lower.contains('إكسسوار') || lower.contains('اكسسوار') || lower.contains('jewel')) {
      return Icons.diamond_rounded;
    }
    if (lower.contains('عطور') || lower.contains('عطر') || lower.contains('perfume')) {
      return Icons.local_florist_rounded;
    }
    if (lower.contains('ساعات') || lower.contains('ساعة') || lower.contains('watch')) {
      return Icons.watch_rounded;
    }
    if (lower.contains('نساء') || lower.contains('نسائ') || lower.contains('women')) {
      return Icons.woman_rounded;
    }
    if (lower.contains('رجال') || lower.contains('رجالي') || lower.contains('men')) {
      return Icons.man_rounded;
    }
    return Icons.category_rounded;
  }

  @override
  Widget build(BuildContext context) {
    if (categories.isEmpty && !showBackButton && !isLoading) {
      return const SizedBox.shrink();
    }

    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final isAllSelected =
        selectedCategoryIds.isEmpty && selectedCategoryId == null;

    final entries = <Widget>[];

    if (showBackButton && onBack != null) {
      entries.add(
        _CategoryBarPill(
          label: 'رجوع',
          icon: isRtl
              ? Icons.arrow_forward_ios_rounded
              : Icons.arrow_back_ios_new_rounded,
          selected: false,
          onTap: onBack!,
        ),
      );
    }

    if (showAllPill && onSelectAll != null) {
      entries.add(
        _CategoryBarPill(
          label: 'الكل',
          selected: isAllSelected,
          onTap: onSelectAll!,
        ),
      );
    }

    if (isLoading && categories.isEmpty) {
      for (final w in const [84.0, 96.0, 78.0]) {
        entries.add(_CategorySkeletonPill(width: w));
      }
    } else {
      for (final cat in categories) {
        final isSelected =
            selectedCategoryIds.contains(cat.id) ||
            selectedCategoryId == cat.id;
        entries.add(
          _CategoryBarPill(
            label: cat.name,
            icon: _iconForCategory(cat.name),
            selected: isSelected,
            hasChildren: cat.hasChildren == true,
            onTap: () => onSelect(cat),
          ),
        );
      }
    }

    return SizedBox(
      height: 52,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        child: ListView.separated(
          key: ValueKey('cats_${isLoading}_${categories.length}_$showBackButton'),
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          itemCount: entries.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (_, index) => entries[index],
        ),
      ),
    );
  }
}

class _CategorySkeletonPill extends StatelessWidget {
  final double width;
  const _CategorySkeletonPill({required this.width});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: 38,
      decoration: BoxDecoration(
        color: context.card.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.border.withValues(alpha: 0.4)),
      ),
    );
  }
}

class _CategoryBarPill extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool selected;
  final bool hasChildren;
  final VoidCallback onTap;

  const _CategoryBarPill({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.hasChildren = false,
  });

  @override
  Widget build(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            gradient: selected ? BrandGradients.royalBurgundy : null,
            color: selected ? null : context.card,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected
                  ? BrandColors.gold.withValues(alpha: 0.45)
                  : context.border.withValues(alpha: 0.7),
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: BrandColors.burgundy.withValues(alpha: 0.2),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 16,
                  color: selected ? Colors.white : context.primary,
                ),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: TextStyle(
                  color: selected ? Colors.white : context.foreground,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w700,
                  fontSize: 13,
                  fontFamily: 'Cairo',
                ),
              ),
              if (hasChildren) ...[
                const SizedBox(width: 4),
                Icon(
                  isRtl ? Icons.chevron_left_rounded : Icons.chevron_right_rounded,
                  size: 16,
                  color: selected ? Colors.white : context.primary,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

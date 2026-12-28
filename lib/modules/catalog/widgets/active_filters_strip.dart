import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/filter_facets_model.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/app_filter_sheet.dart';

/// شريط الفلاتر النشطة المشترك أعلى شبكات المنتجات (التصنيفات، العروض السريعة، نتائج البحث)
/// يمنح المستخدم رؤية فورية وتفاعلاً مباشراً بإزالة أي فلتر أو تعديل الكل دون الحاجة لفتح نافذة الفلتر.
class ActiveFiltersStrip extends StatelessWidget {
  const ActiveFiltersStrip({
    super.key,
    required this.filter,
    required this.facets,
    required this.onUpdateFilter,
    required this.onClearAll,
    required this.onOpenFilterSheet,
    this.resultsCount,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
  });

  final AppFilterResult filter;
  final FilterFacets? facets;
  final int? resultsCount;
  final ValueChanged<AppFilterResult> onUpdateFilter;
  final VoidCallback onClearAll;
  final VoidCallback onOpenFilterSheet;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final items = _buildFilterChips(isArabic);
    if (items.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: padding,
      child: Material(
        color: context.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: context.primary.withValues(alpha: 0.22)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  InkWell(
                    onTap: onOpenFilterSheet,
                    borderRadius: BorderRadius.circular(10),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 2,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.filter_alt_rounded,
                            size: 16,
                            color: context.primary,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            isArabic
                                ? 'فلاتر نشطة (${items.length})'
                                : 'Active Filters (${items.length})',
                            style: TextStyle(
                              color: context.foreground,
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          if (resultsCount != null) ...[
                            Text(
                              isArabic
                                  ? '  •  $resultsCount نتيجة'
                                  : '  •  $resultsCount items',
                              style: TextStyle(
                                color: context.mutedForeground,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const Spacer(),
                  InkWell(
                    onTap: onClearAll,
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      child: Text(
                        isArabic ? 'مسح الكل' : 'Clear all',
                        style: TextStyle(
                          color: context.primary,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: [
                    for (int i = 0; i < items.length; i++) ...[
                      if (i > 0) const SizedBox(width: 6),
                      _ActiveFilterChip(
                        label: items[i].label,
                        onTapLabel: onOpenFilterSheet,
                        onRemove: items[i].onRemove,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<_StripChipData> _buildFilterChips(bool isArabic) {
    final chips = <_StripChipData>[];
    final catNames = <int, String>{
      if (facets != null)
        for (final c in facets!.categories) c.id: c.name,
      for (final c in filter.categoryNavigationPath) c.id: c.name,
      ...filter.selectedCategoryNames,
    };

    for (final catId in filter.selectedCategories) {
      chips.add(
        _StripChipData(
          label: catNames[catId] ?? (isArabic ? 'تصنيف #$catId' : 'Category #$catId'),
          onRemove: () {
            final nextCats = Set<int>.from(filter.selectedCategories)
              ..remove(catId);
            final nextNames = Map<int, String>.from(filter.selectedCategoryNames)
              ..remove(catId);
            _applyOrClear(
              filter.copyWith(
                selectedCategories: nextCats,
                selectedCategoryNames: nextNames,
                categoryNavigationPath:
                    nextCats.isEmpty ? const <CategoryFacetItem>[] : null,
              ),
            );
          },
        ),
      );
    }

    final brandNames = <int, String>{
      if (facets != null)
        for (final b in facets!.brands) b.id: b.name,
      ...filter.selectedBrandNames,
    };
    for (final brandId in filter.selectedBrandIds) {
      chips.add(
        _StripChipData(
          label: brandNames[brandId] ?? (isArabic ? 'ماركة #$brandId' : 'Brand #$brandId'),
          onRemove: () {
            final nextBrands = Set<int>.from(filter.selectedBrandIds)
              ..remove(brandId);
            final nextNames = Map<int, String>.from(filter.selectedBrandNames)
              ..remove(brandId);
            _applyOrClear(
              filter.copyWith(
                selectedBrandIds: nextBrands,
                selectedBrandNames: nextNames,
              ),
            );
          },
        ),
      );
    }

    final attrsById = {
      if (facets != null)
        for (final a in facets!.attributes) a.id: a,
    };
    for (final entry in filter.selectedAttributes.entries) {
      final group = attrsById[entry.key];
      final valById = {
        if (group != null)
          for (final v in group.values) v.id: v.name,
      };
      for (final valId in entry.value) {
        final resolvedFromFacets = valById[valId];
        final label = resolvedFromFacets != null
            ? (group != null
                  ? '${group.name}: $resolvedFromFacets'
                  : resolvedFromFacets)
            : (filter.selectedAttributeNames[valId] ?? '#$valId');
        chips.add(
          _StripChipData(
            label: label,
            onRemove: () {
              final nextMap = <int, Set<int>>{};
              for (final e in filter.selectedAttributes.entries) {
                nextMap[e.key] = Set<int>.from(e.value);
              }
              nextMap[entry.key]?.remove(valId);
              if (nextMap[entry.key]?.isEmpty ?? false) {
                nextMap.remove(entry.key);
              }
              final nextAttrNames = Map<int, String>.from(
                filter.selectedAttributeNames,
              )..remove(valId);
              _applyOrClear(
                filter.copyWith(
                  selectedAttributes: nextMap,
                  selectedAttributeNames: nextAttrNames,
                ),
              );
            },
          ),
        );
      }
    }

    final minBound = facets?.priceRange.min ?? 0.0;
    final maxBound = facets?.priceRange.max ?? 500.0;
    if (maxBound > minBound &&
        (filter.priceRange.start > minBound + 0.01 ||
            filter.priceRange.end < maxBound - 0.01)) {
      chips.add(
        _StripChipData(
          label:
              '${filter.priceRange.start.toInt()} - ${filter.priceRange.end.toInt()} ر.ي',
          onRemove: () => _applyOrClear(
            filter.copyWith(priceRange: RangeValues(minBound, maxBound)),
          ),
        ),
      );
    }

    if (filter.inStockOnly) {
      chips.add(
        _StripChipData(
          label: isArabic ? 'متوفر فقط' : 'In stock',
          onRemove: () => _applyOrClear(filter.copyWith(inStockOnly: false)),
        ),
      );
    }

    if (filter.discountOnly) {
      chips.add(
        _StripChipData(
          label: isArabic ? 'عروض وتخفيضات' : 'On sale',
          onRemove: () => _applyOrClear(filter.copyWith(discountOnly: false)),
        ),
      );
    }

    if (filter.sort != FilterSort.popular) {
      chips.add(
        _StripChipData(
          label: _sortLabel(filter.sort),
          onRemove: () => _applyOrClear(
            filter.copyWith(sort: FilterSort.popular),
          ),
        ),
      );
    }

    return chips;
  }

  void _applyOrClear(AppFilterResult next) {
    final minBound = facets?.priceRange.min ?? 0.0;
    final maxBound = facets?.priceRange.max ?? 500.0;
    final hasPrice = maxBound > minBound &&
        (next.priceRange.start > minBound + 0.01 ||
            next.priceRange.end < maxBound - 0.01);

    final stillActive = next.selectedBrandIds.isNotEmpty ||
        next.selectedAttributes.values.any((s) => s.isNotEmpty) ||
        next.inStockOnly ||
        next.discountOnly ||
        hasPrice;

    if (!stillActive) {
      onClearAll();
    } else {
      onUpdateFilter(next);
    }
  }

  String _sortLabel(FilterSort sort) {
    switch (sort) {
      case FilterSort.popular:
        return Tk.listingSortPopular.tr;
      case FilterSort.newest:
        return Tk.listingSortNewest.tr;
      case FilterSort.priceHighToLow:
        return Tk.listingSortPriceHigh.tr;
      case FilterSort.priceLowToHigh:
        return Tk.listingSortPriceLow.tr;
    }
  }
}

class _StripChipData {
  final String label;
  final VoidCallback onRemove;

  const _StripChipData({required this.label, required this.onRemove});
}

class _ActiveFilterChip extends StatelessWidget {
  final String label;
  final VoidCallback onTapLabel;
  final VoidCallback onRemove;

  const _ActiveFilterChip({
    required this.label,
    required this.onTapLabel,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.primary.withValues(alpha: 0.10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(99),
        side: BorderSide(color: context.primary.withValues(alpha: 0.28)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            onTap: onTapLabel,
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(10, 6, 4, 6),
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: context.primary,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          InkWell(
            onTap: onRemove,
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(4, 6, 8, 6),
              child: Icon(
                Icons.cancel_rounded,
                size: 16,
                color: context.primary.withValues(alpha: 0.85),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

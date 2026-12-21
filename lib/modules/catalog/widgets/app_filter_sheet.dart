import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/constants/app_env.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/utils/app_mock_content_utils.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/filter_facets_model.dart';

enum FilterSegment { clothes, shoes }

enum FilterSort { popular, newest, priceHighToLow, priceLowToHigh }

/// كائن الفلاتر المحددة (Applied / Draft Filters) مع حفظ مسار تصفح التصنيفات وأسماء العناصر
class AppFilterResult {
  final Set<int> selectedCategories;
  final Set<int> selectedBrandIds;
  final Map<int, Set<int>> selectedAttributes;
  final RangeValues priceRange;
  final FilterSort sort;
  final bool inStockOnly;
  final bool discountOnly;

  /// مسار التنقل داخل شجرة التصنيفات (مستقل عن الفئات المحددة لإعادة فتح آخر مستوى بدقة)
  final List<CategoryFacetItem> categoryNavigationPath;

  /// خرائط اختيارية لحفظ أسماء التصنيفات والماركات المحددة لعرضها فوراً في شريط الفلاتر على الشاشة
  final Map<int, String> selectedCategoryNames;
  final Map<int, String> selectedBrandNames;

  // حقول كلاسيكية للحفاظ على التوافق التام مع الشاشات السابقة
  final int selectedSizeIndex;
  final FilterSegment segment;
  final int selectedColorIndex;

  const AppFilterResult({
    this.selectedCategories = const <int>{},
    this.selectedBrandIds = const <int>{},
    this.selectedAttributes = const <int, Set<int>>{},
    required this.priceRange,
    this.sort = FilterSort.popular,
    this.inStockOnly = false,
    this.discountOnly = false,
    this.categoryNavigationPath = const <CategoryFacetItem>[],
    this.selectedCategoryNames = const <int, String>{},
    this.selectedBrandNames = const <int, String>{},
    this.selectedSizeIndex = 2,
    this.segment = FilterSegment.clothes,
    this.selectedColorIndex = 0,
  });

  AppFilterResult copyWith({
    Set<int>? selectedCategories,
    Set<int>? selectedBrandIds,
    Map<int, Set<int>>? selectedAttributes,
    RangeValues? priceRange,
    FilterSort? sort,
    bool? inStockOnly,
    bool? discountOnly,
    List<CategoryFacetItem>? categoryNavigationPath,
    Map<int, String>? selectedCategoryNames,
    Map<int, String>? selectedBrandNames,
    int? selectedSizeIndex,
    FilterSegment? segment,
    int? selectedColorIndex,
  }) {
    return AppFilterResult(
      selectedCategories: selectedCategories ?? this.selectedCategories,
      selectedBrandIds: selectedBrandIds ?? this.selectedBrandIds,
      selectedAttributes: selectedAttributes ?? this.selectedAttributes,
      priceRange: priceRange ?? this.priceRange,
      sort: sort ?? this.sort,
      inStockOnly: inStockOnly ?? this.inStockOnly,
      discountOnly: discountOnly ?? this.discountOnly,
      categoryNavigationPath:
          categoryNavigationPath ?? this.categoryNavigationPath,
      selectedCategoryNames:
          selectedCategoryNames ?? this.selectedCategoryNames,
      selectedBrandNames: selectedBrandNames ?? this.selectedBrandNames,
      selectedSizeIndex: selectedSizeIndex ?? this.selectedSizeIndex,
      segment: segment ?? this.segment,
      selectedColorIndex: selectedColorIndex ?? this.selectedColorIndex,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AppFilterResult &&
        setEquals(other.selectedCategories, selectedCategories) &&
        setEquals(other.selectedBrandIds, selectedBrandIds) &&
        _mapOfSetsEquals(other.selectedAttributes, selectedAttributes) &&
        other.priceRange == priceRange &&
        other.sort == sort &&
        other.inStockOnly == inStockOnly &&
        other.discountOnly == discountOnly &&
        listEquals(other.categoryNavigationPath, categoryNavigationPath) &&
        mapEquals(other.selectedCategoryNames, selectedCategoryNames) &&
        mapEquals(other.selectedBrandNames, selectedBrandNames) &&
        other.selectedSizeIndex == selectedSizeIndex &&
        other.segment == segment &&
        other.selectedColorIndex == selectedColorIndex;
  }

  @override
  int get hashCode => Object.hash(
    Object.hashAll(selectedCategories),
    Object.hashAll(selectedBrandIds),
    priceRange,
    sort,
    inStockOnly,
    discountOnly,
    Object.hashAll(categoryNavigationPath),
    selectedCategoryNames.length,
    selectedBrandNames.length,
    selectedSizeIndex,
    segment,
    selectedColorIndex,
  );

  static bool _mapOfSetsEquals(Map<int, Set<int>> a, Map<int, Set<int>> b) {
    if (a.length != b.length) return false;
    for (final key in a.keys) {
      if (!b.containsKey(key)) return false;
      if (!setEquals(a[key], b[key])) return false;
    }
    return true;
  }
}

/// دالة تحميل التصنيفات تدريجياً حسب المعرّف الأب (null = التصنيفات الجذرية)
typedef CategoryChildrenLoader = Future<List<CategoryFacetItem>> Function(
  int? parentId,
);

/// دالة استرجاع سلسلة الأسلاف للتصنيف [Root, ..., Target] عند فقدان المسار في الذاكرة
typedef CategoryAncestorsLoader = Future<List<CategoryFacetItem>> Function(
  int categoryId,
);

/// دالة تحميل العلامات التجارية عند عدم توفرها في استجابة الفاسيتس الأولية
typedef BrandsLoader = Future<List<BrandFacetItem>> Function(String? search);

/// دالة إعادة تحميل خيارات الفلترة ديناميكياً عند تغيير الفئة داخل الورقة
typedef FacetsLoader = Future<FilterFacets?> Function(int? categoryId);

/// ورقة فلترة متجرية نظيفة وواضحة بمجرد النظر مع شريط تنقل سريع للأقسام
class AppFilterSheet extends StatefulWidget {
  const AppFilterSheet({
    super.key,
    this.initial,
    this.facets,
    this.initialCategoryContextId,
    this.onLoadCategories,
    this.onResolveCategoryAncestors,
    this.onLoadBrands,
    this.onLoadFacets,
  });

  final AppFilterResult? initial;
  final FilterFacets? facets;
  final int? initialCategoryContextId;
  final CategoryChildrenLoader? onLoadCategories;
  final CategoryAncestorsLoader? onResolveCategoryAncestors;
  final BrandsLoader? onLoadBrands;
  final FacetsLoader? onLoadFacets;

  @override
  State<AppFilterSheet> createState() => _AppFilterSheetState();
}

class _AppFilterSheetState extends State<AppFilterSheet> {
  final _fallbackCategories = AppMockContentUtils.filterCategoryKeys;
  final _fallbackSizes = const ['XS', 'S', 'M', 'L', 'XL', '2XL'];
  final _fallbackColors = const [
    0xFF2563EB,
    0xFF111827,
    0xFF6B7280,
    0xFF0EA5E9,
    0xFFDC2626,
    0xFF06B6D4,
    0xFFF59E0B,
    0xFF8B5CF6,
  ];

  final GlobalKey _categoriesKey = GlobalKey();
  final GlobalKey _brandsKey = GlobalKey();
  final GlobalKey _attributesKey = GlobalKey();
  final GlobalKey _priceKey = GlobalKey();
  final GlobalKey _availabilitySortKey = GlobalKey();

  late AppFilterResult state;
  FilterFacets? _activeFacets;
  bool _loadingFacets = false;
  int _facetsRequestSeq = 0;
  int _categoryResetEpoch = 0;
  final Map<int, String> _knownCategoryNames = {};
  List<BrandFacetItem> _lazyBrands = const [];
  bool _loadingLazyBrands = false;

  double get _minBound => _activeFacets?.priceRange.min ?? 0.0;

  double get _maxBound {
    final facetMax = _activeFacets?.priceRange.max;
    if (facetMax != null && facetMax > _minBound) {
      return facetMax;
    }
    return math.max(_minBound + 100.0, 500.0);
  }

  List<BrandFacetItem> get _effectiveBrands {
    // Distinguish between "facets not received yet" (null -> lazy fallback)
    // and "server returned an authoritative empty list" (non-null -> keep empty).
    final facetBrands = _activeFacets?.brands;
    if (facetBrands != null) {
      return facetBrands;
    }
    return _lazyBrands;
  }

  @override
  void initState() {
    super.initState();
    _activeFacets = widget.facets;
    _seedKnownCategoryNames();
    if (widget.initial != null) {
      state = widget.initial!;
    } else {
      state = AppFilterResult(priceRange: RangeValues(_minBound, _maxBound));
    }

    if (_activeFacets == null && widget.onLoadBrands != null) {
      _loadBrandsLazily();
    }
  }

  void _seedKnownCategoryNames() {
    if (_activeFacets != null) {
      for (final c in _activeFacets!.categories) {
        _knownCategoryNames[c.id] = c.name;
      }
    }
    if (widget.initial != null) {
      for (final c in widget.initial!.categoryNavigationPath) {
        _knownCategoryNames[c.id] = c.name;
      }
      _knownCategoryNames.addAll(widget.initial!.selectedCategoryNames);
    }
  }

  Future<void> _refreshFacetsForCategories(Set<int> selectedCategories) async {
    final loader = widget.onLoadFacets;
    if (loader == null) return;

    final seq = ++_facetsRequestSeq;
    final int? targetCategoryId = selectedCategories.isNotEmpty
        ? selectedCategories.first
        : null;

    setState(() => _loadingFacets = true);
    try {
      final nextFacets = await loader(targetCategoryId);
      if (!mounted || seq != _facetsRequestSeq) return;

      if (nextFacets == null) {
        setState(() => _loadingFacets = false);
        return;
      }

      setState(() {
        _activeFacets = nextFacets;
        _loadingFacets = false;

        for (final c in nextFacets.categories) {
          _knownCategoryNames[c.id] = c.name;
        }

        // Prune draft brand/attribute selections that are no longer valid for this category.
        final validBrandIds = nextFacets.brands.map((b) => b.id).toSet();
        final nextBrands = state.selectedBrandIds
            .where(validBrandIds.contains)
            .toSet();
        final nextBrandNames = Map<int, String>.from(state.selectedBrandNames)
          ..removeWhere((id, _) => !nextBrands.contains(id));

        final validAttrValues = <int, Set<int>>{
          for (final g in nextFacets.attributes)
            g.id: g.values.map((v) => v.id).toSet(),
        };
        final nextAttrs = <int, Set<int>>{};
        for (final entry in state.selectedAttributes.entries) {
          final allowed = validAttrValues[entry.key];
          if (allowed == null) continue;
          final kept = entry.value.where(allowed.contains).toSet();
          if (kept.isNotEmpty) {
            nextAttrs[entry.key] = kept;
          }
        }

        final newMin = _minBound;
        final newMax = _maxBound;
        final nextPrice =
            (state.priceRange.end < newMin || state.priceRange.start > newMax)
                ? RangeValues(newMin, newMax)
                : RangeValues(
                    state.priceRange.start.clamp(newMin, newMax),
                    state.priceRange.end.clamp(newMin, newMax),
                  );

        state = state.copyWith(
          selectedBrandIds: nextBrands,
          selectedBrandNames: nextBrandNames,
          selectedAttributes: nextAttrs,
          priceRange: nextPrice,
        );
      });
    } catch (_) {
      if (!mounted || seq != _facetsRequestSeq) return;
      setState(() => _loadingFacets = false);
    }
  }

  Future<void> _loadBrandsLazily() async {
    setState(() => _loadingLazyBrands = true);
    try {
      final loaded = await widget.onLoadBrands!(null);
      if (!mounted) return;
      setState(() {
        _lazyBrands = loaded;
        _loadingLazyBrands = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingLazyBrands = false);
    }
  }

  void _registerResolvedCategories(List<CategoryFacetItem> items) {
    var added = false;
    final nextNames = Map<int, String>.from(state.selectedCategoryNames);
    for (final c in items) {
      if (_knownCategoryNames[c.id] != c.name) {
        _knownCategoryNames[c.id] = c.name;
        added = true;
      }
      if (state.selectedCategories.contains(c.id)) {
        nextNames[c.id] = c.name;
      }
    }
    if (added && mounted) {
      setState(() {
        state = state.copyWith(selectedCategoryNames: nextNames);
      });
    }
  }

  bool get _hasModifiedPrice =>
      state.priceRange.start > _minBound + 0.01 ||
      state.priceRange.end < _maxBound - 0.01;

  int get _draftActiveCount {
    var count = 0;
    count += state.selectedCategories.length;
    count += state.selectedBrandIds.length;
    for (final values in state.selectedAttributes.values) {
      count += values.length;
    }
    if (_hasModifiedPrice) count++;
    if (state.inStockOnly) count++;
    if (state.discountOnly) count++;
    if (state.sort != FilterSort.popular) count++;
    return count;
  }

  void _reset() {
    setState(() {
      _categoryResetEpoch++;
      state = AppFilterResult(
        selectedCategories: const <int>{},
        selectedBrandIds: const <int>{},
        selectedAttributes: const <int, Set<int>>{},
        priceRange: RangeValues(_minBound, _maxBound),
        sort: FilterSort.popular,
        inStockOnly: false,
        discountOnly: false,
        categoryNavigationPath: const <CategoryFacetItem>[],
        selectedCategoryNames: const <int, String>{},
        selectedBrandNames: const <int, String>{},
        selectedSizeIndex: 2,
        segment: FilterSegment.clothes,
        selectedColorIndex: 0,
      );
    });
    _refreshFacetsForCategories(const <int>{});
  }

  void _scrollToSection(GlobalKey key) {
    final targetContext = key.currentContext;
    if (targetContext == null) return;
    Scrollable.ensureVisible(
      targetContext,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      alignment: 0.03,
    );
  }

  void _removeCategoryChip(int id) {
    setState(() {
      final next = Set<int>.from(state.selectedCategories)..remove(id);
      final nextNames = Map<int, String>.from(state.selectedCategoryNames)
        ..remove(id);
      if (next.isEmpty) {
        _categoryResetEpoch++;
      }
      state = state.copyWith(
        selectedCategories: next,
        selectedCategoryNames: nextNames,
        categoryNavigationPath: next.isEmpty
            ? const <CategoryFacetItem>[]
            : null,
      );
    });
    _refreshFacetsForCategories(state.selectedCategories);
  }

  List<_ActiveFilterPill> _buildActivePills(bool isArabic) {
    final pills = <_ActiveFilterPill>[];

    for (final id in state.selectedCategories) {
      final label =
          _knownCategoryNames[id] ??
          state.selectedCategoryNames[id] ??
          (isArabic ? 'تصنيف #$id' : 'Category #$id');
      pills.add(
        _ActiveFilterPill(
          label: label,
          onRemove: () => _removeCategoryChip(id),
        ),
      );
    }

    final brandById = {
      ...state.selectedBrandNames,
      for (final b in _effectiveBrands) b.id: b.name,
    };
    for (final id in state.selectedBrandIds) {
      pills.add(
        _ActiveFilterPill(
          label: brandById[id] ?? (isArabic ? 'ماركة #$id' : 'Brand #$id'),
          onRemove: () {
            setState(() {
              final next = Set<int>.from(state.selectedBrandIds)..remove(id);
              final nextNames = Map<int, String>.from(state.selectedBrandNames)
                ..remove(id);
              state = state.copyWith(
                selectedBrandIds: next,
                selectedBrandNames: nextNames,
              );
            });
          },
        ),
      );
    }

    final attrGroups = _activeFacets?.attributes ?? const [];
    final attrById = {for (final a in attrGroups) a.id: a};
    for (final entry in state.selectedAttributes.entries) {
      final group = attrById[entry.key];
      final valuesById = {
        if (group != null)
          for (final v in group.values) v.id: v.name,
      };
      for (final valId in entry.value) {
        final name = valuesById[valId];
        if (name == null) continue;
        pills.add(
          _ActiveFilterPill(
            label: group != null ? '${group.name}: $name' : name,
            onRemove: () {
              setState(() {
                final map = Map<int, Set<int>>.from(state.selectedAttributes);
                final nextSet = Set<int>.from(map[entry.key] ?? const <int>{})
                  ..remove(valId);
                if (nextSet.isEmpty) {
                  map.remove(entry.key);
                } else {
                  map[entry.key] = nextSet;
                }
                state = state.copyWith(selectedAttributes: map);
              });
            },
          ),
        );
      }
    }

    if (_hasModifiedPrice) {
      pills.add(
        _ActiveFilterPill(
          label: isArabic
              ? '${state.priceRange.start.toInt()} - ${state.priceRange.end.toInt()} ر.ي'
              : '${state.priceRange.start.toInt()} - ${state.priceRange.end.toInt()} YER',
          onRemove: () => setState(
            () => state = state.copyWith(
              priceRange: RangeValues(_minBound, _maxBound),
            ),
          ),
        ),
      );
    }

    if (state.inStockOnly) {
      pills.add(
        _ActiveFilterPill(
          label: isArabic ? 'متوفر فقط' : 'In stock',
          onRemove: () =>
              setState(() => state = state.copyWith(inStockOnly: false)),
        ),
      );
    }

    if (state.discountOnly) {
      pills.add(
        _ActiveFilterPill(
          label: isArabic ? 'عروض وتخفيضات' : 'On sale',
          onRemove: () =>
              setState(() => state = state.copyWith(discountOnly: false)),
        ),
      );
    }

    if (state.sort != FilterSort.popular) {
      pills.add(
        _ActiveFilterPill(
          label: _sortLabel(state.sort),
          onRemove: () =>
              setState(() => state = state.copyWith(sort: FilterSort.popular)),
        ),
      );
    }

    return pills;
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

  @override
  Widget build(BuildContext context) {
    final maxH = MediaQuery.of(context).size.height * 0.92;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final hasDynamicFacets = _activeFacets != null;
    final activeCount = _draftActiveCount;
    final activePills = _buildActivePills(isArabic);

    final clampedStart = state.priceRange.start.clamp(_minBound, _maxBound);
    final clampedEnd = state.priceRange.end.clamp(clampedStart, _maxBound);
    final currentSliderValues = RangeValues(clampedStart, clampedEnd);

    final brands = _effectiveBrands;
    final showCategoriesSection =
        widget.onLoadCategories != null ||
        (hasDynamicFacets && _activeFacets!.categories.isNotEmpty);
    final showBrandsSection = _loadingLazyBrands || brands.isNotEmpty;
    final showAttributesSection =
        hasDynamicFacets &&
        _activeFacets!.attributes.any((a) => a.values.isNotEmpty);

    final selectedAttrsCount = state.selectedAttributes.values.fold<int>(
      0,
      (sum, set) => sum + set.length,
    );

    return AnimatedPadding(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        height: maxH,
        decoration: BoxDecoration(
          color: context.background,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(
                alpha: context.isDark ? 0.45 : 0.16,
              ),
              blurRadius: 28,
              offset: const Offset(0, -10),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            // =================================================================
            // Clean Editorial Header + Clear Quick-Jump Bar
            // =================================================================
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: context.border,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(18, 12, 12, 10),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: context.primary.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.filter_alt_rounded,
                      size: 22,
                      color: context.primary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              Tk.filterTitle.tr,
                              style: TextStyle(
                                color: context.foreground,
                                fontSize: 20,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            if (activeCount > 0) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: context.primary,
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: Text(
                                  '$activeCount',
                                  style: TextStyle(
                                    color: context.primaryForeground,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        Text(
                          isArabic
                              ? 'اختر المواصفات للوصول السريع لما يناسبك'
                              : 'Choose options to narrow down products',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: context.mutedForeground,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Material(
                    color: context.card,
                    shape: CircleBorder(
                      side: BorderSide(
                        color: context.border.withValues(alpha: 0.7),
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.close_rounded, size: 20),
                      color: context.foreground,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                ],
              ),
            ),

            if (_loadingFacets)
              const LinearProgressIndicator(minHeight: 2),

            // Section Quick-Jump Rail
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsetsDirectional.fromSTEB(18, 0, 18, 10),
              child: Row(
                children: [
                  if (showCategoriesSection) ...[
                    _QuickJumpPill(
                      icon: Icons.account_tree_outlined,
                      label: isArabic ? 'الأقسام' : 'Categories',
                      badgeCount: state.selectedCategories.length,
                      onTap: () => _scrollToSection(_categoriesKey),
                    ),
                    const SizedBox(width: 8),
                  ],
                  if (showBrandsSection) ...[
                    _QuickJumpPill(
                      icon: Icons.storefront_outlined,
                      label: isArabic ? 'الماركات' : 'Brands',
                      badgeCount: state.selectedBrandIds.length,
                      onTap: () => _scrollToSection(_brandsKey),
                    ),
                    const SizedBox(width: 8),
                  ],
                  if (showAttributesSection) ...[
                    _QuickJumpPill(
                      icon: Icons.style_outlined,
                      label: isArabic ? 'الألوان والمقاسات' : 'Colors & Sizes',
                      badgeCount: selectedAttrsCount,
                      onTap: () => _scrollToSection(_attributesKey),
                    ),
                    const SizedBox(width: 8),
                  ],
                  _QuickJumpPill(
                    icon: Icons.sell_outlined,
                    label: Tk.filterPrice.tr,
                    badgeCount: _hasModifiedPrice ? 1 : 0,
                    onTap: () => _scrollToSection(_priceKey),
                  ),
                  const SizedBox(width: 8),
                  _QuickJumpPill(
                    icon: Icons.swap_vert_rounded,
                    label: isArabic ? 'التوفر والترتيب' : 'Stock & Sort',
                    badgeCount:
                        (state.inStockOnly ? 1 : 0) +
                        (state.discountOnly ? 1 : 0) +
                        (state.sort != FilterSort.popular ? 1 : 0),
                    onTap: () => _scrollToSection(_availabilitySortKey),
                  ),
                ],
              ),
            ),

            // Active Draft Pills Dock
            if (activePills.isNotEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsetsDirectional.fromSTEB(18, 8, 18, 10),
                decoration: BoxDecoration(
                  color: context.primary.withValues(alpha: 0.05),
                  border: Border(
                    top: BorderSide(
                      color: context.border.withValues(alpha: 0.55),
                    ),
                  ),
                ),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: Row(
                    children: [
                      Text(
                        isArabic ? 'المفعّلة:' : 'Active:',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: context.mutedForeground,
                        ),
                      ),
                      const SizedBox(width: 8),
                      for (int i = 0; i < activePills.length; i++) ...[
                        if (i > 0) const SizedBox(width: 6),
                        _SelectedFilterChip(pill: activePills[i]),
                      ],
                    ],
                  ),
                ),
              ),
            Divider(
              height: 1,
              thickness: 1,
              color: context.border.withValues(alpha: 0.65),
            ),

            // =================================================================
            // Clean Sectioned Scrollable Body (No nested box clutter)
            // =================================================================
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsetsDirectional.fromSTEB(18, 16, 18, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 1. Hierarchical Categories
                    if (showCategoriesSection) ...[
                      KeyedSubtree(
                        key: _categoriesKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _FlatSectionHeader(
                              title: isArabic ? 'الأقسام' : 'Categories',
                              subtitle: isArabic
                                  ? 'اضغط على القسم لتصفح فروعه، أو المربع للاختيار المباشر'
                                  : 'Tap a category to browse subcategories, or checkbox to select',
                              activeCount: state.selectedCategories.length,
                            ),
                            const SizedBox(height: 10),
                            _HierarchicalCategoriesSection(
                              categories: _activeFacets?.categories ?? const [],
                              selected: state.selectedCategories,
                              initialNavigationPath:
                                  state.categoryNavigationPath,
                              initialCategoryContextId:
                                  widget.initialCategoryContextId,
                              resetEpoch: _categoryResetEpoch,
                              onLoadCategories: widget.onLoadCategories,
                              onResolveCategoryAncestors:
                                  widget.onResolveCategoryAncestors,
                              onCategoriesResolved: _registerResolvedCategories,
                              onNavigationPathChanged: (path) {
                                if (!mounted) return;
                                setState(() {
                                  state = state.copyWith(
                                    categoryNavigationPath: path,
                                  );
                                });
                              },
                              onToggle: (id) {
                                setState(() {
                                  final next = Set<int>.from(
                                    state.selectedCategories,
                                  );
                                  final nextNames = Map<int, String>.from(
                                    state.selectedCategoryNames,
                                  );
                                  if (next.contains(id)) {
                                    next.remove(id);
                                    nextNames.remove(id);
                                  } else {
                                    next.add(id);
                                    final name = _knownCategoryNames[id];
                                    if (name != null) {
                                      nextNames[id] = name;
                                    }
                                  }
                                  state = state.copyWith(
                                    selectedCategories: next,
                                    selectedCategoryNames: nextNames,
                                  );
                                });
                                _refreshFacetsForCategories(
                                  state.selectedCategories,
                                );
                              },
                              onBatchUpdate: (next) {
                                setState(() {
                                  final nextNames = <int, String>{};
                                  for (final id in next) {
                                    final name =
                                        _knownCategoryNames[id] ??
                                        state.selectedCategoryNames[id];
                                    if (name != null) {
                                      nextNames[id] = name;
                                    }
                                  }
                                  state = state.copyWith(
                                    selectedCategories: next,
                                    selectedCategoryNames: nextNames,
                                  );
                                });
                                _refreshFacetsForCategories(next);
                              },
                            ),
                          ],
                        ),
                      ),
                      const _SectionDivider(),
                    ] else if (!hasDynamicFacets && AppEnv.enableMockData) ...[
                      _FlatSectionHeader(
                        title: isArabic ? 'الأقسام' : 'Categories',
                      ),
                      const SizedBox(height: 10),
                      _CategoriesGridResponsive(
                        categories: _fallbackCategories,
                        selected: state.selectedCategories,
                        onToggle: (i) {
                          setState(() {
                            final selected = {...state.selectedCategories};
                            selected.contains(i)
                                ? selected.remove(i)
                                : selected.add(i);
                            state = state.copyWith(
                              selectedCategories: selected,
                            );
                          });
                        },
                      ),
                      const _SectionDivider(),
                    ],

                    // 2. Redesigned Brand Monogram/Logo Pills
                    if (showBrandsSection) ...[
                      KeyedSubtree(
                        key: _brandsKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _FlatSectionHeader(
                              title: isArabic ? 'العلامات التجارية' : 'Brands',
                              subtitle: isArabic
                                  ? 'الماركات المتوفرة لها نتائج تظهر أولاً'
                                  : 'Brands with matching products appear first',
                              activeCount: state.selectedBrandIds.length,
                            ),
                            const SizedBox(height: 10),
                            if (_loadingLazyBrands && brands.isEmpty)
                              const _BrandsLoadingSkeleton()
                            else
                              _DynamicBrandGridSection(
                                brands: brands,
                                selected: state.selectedBrandIds,
                                onToggle: (id) {
                                  setState(() {
                                    final next = Set<int>.from(
                                      state.selectedBrandIds,
                                    );
                                    final nextNames = Map<int, String>.from(
                                      state.selectedBrandNames,
                                    );
                                    if (next.contains(id)) {
                                      next.remove(id);
                                      nextNames.remove(id);
                                    } else {
                                      next.add(id);
                                      for (final b in brands) {
                                        if (b.id == id) {
                                          nextNames[id] = b.name;
                                          break;
                                        }
                                      }
                                    }
                                    state = state.copyWith(
                                      selectedBrandIds: next,
                                      selectedBrandNames: nextNames,
                                    );
                                  });
                                },
                              ),
                          ],
                        ),
                      ),
                      const _SectionDivider(),
                    ],

                    // 3. Attributes (Colors & Sizes)
                    if (showAttributesSection) ...[
                      KeyedSubtree(
                        key: _attributesKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _FlatSectionHeader(
                              title: isArabic
                                  ? 'الألوان والمقاسات'
                                  : 'Colors & Attributes',
                              activeCount: selectedAttrsCount,
                            ),
                            const SizedBox(height: 12),
                            for (
                              int idx = 0;
                              idx < _activeFacets!.attributes.length;
                              idx++
                            ) ...[
                              if (_activeFacets!
                                  .attributes[idx]
                                  .values
                                  .isNotEmpty) ...[
                                if (idx > 0) const SizedBox(height: 14),
                                _AttributeSubheader(
                                  title: _activeFacets!.attributes[idx].name,
                                  selectedCount:
                                      (state.selectedAttributes[_activeFacets!
                                                  .attributes[idx]
                                                  .id] ??
                                              const <int>{})
                                          .length,
                                ),
                                const SizedBox(height: 8),
                                if (_activeFacets!.attributes[idx].isColor)
                                  _DynamicColorWrap(
                                    values:
                                        _activeFacets!.attributes[idx].values,
                                    selected:
                                        state.selectedAttributes[_activeFacets!
                                            .attributes[idx]
                                            .id] ??
                                        const <int>{},
                                    onToggle: (valId) => _toggleAttribute(
                                      _activeFacets!.attributes[idx].id,
                                      valId,
                                    ),
                                  )
                                else
                                  _DynamicChoiceWrap(
                                    values:
                                        _activeFacets!.attributes[idx].values,
                                    selected:
                                        state.selectedAttributes[_activeFacets!
                                            .attributes[idx]
                                            .id] ??
                                        const <int>{},
                                    onToggle: (valId) => _toggleAttribute(
                                      _activeFacets!.attributes[idx].id,
                                      valId,
                                    ),
                                  ),
                              ],
                            ],
                          ],
                        ),
                      ),
                      const _SectionDivider(),
                    ] else if (!hasDynamicFacets && AppEnv.enableMockData) ...[
                      Row(
                        children: [
                          const _SectionTitle(Tk.filterSize),
                          const Spacer(),
                          _SegmentedControl(
                            left: Tk.filterClothes,
                            right: Tk.filterShoes,
                            index: state.segment == FilterSegment.clothes
                                ? 0
                                : 1,
                            onChanged: (v) {
                              setState(() {
                                state = state.copyWith(
                                  segment: v == 0
                                      ? FilterSegment.clothes
                                      : FilterSegment.shoes,
                                );
                              });
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      _ChoiceWrap(
                        items: _fallbackSizes,
                        selectedIndex: state.selectedSizeIndex,
                        onTap: (i) => setState(
                          () => state = state.copyWith(selectedSizeIndex: i),
                        ),
                        minItemWidth: 44,
                      ),
                      const SizedBox(height: 16),
                      const _SectionTitle(Tk.filterColor),
                      const SizedBox(height: 10),
                      _ColorWrap(
                        colors: _fallbackColors.map((e) => Color(e)).toList(),
                        selectedIndex: state.selectedColorIndex,
                        onTap: (i) => setState(
                          () => state = state.copyWith(selectedColorIndex: i),
                        ),
                      ),
                      const _SectionDivider(),
                    ],

                    // 4. Price Range
                    KeyedSubtree(
                      key: _priceKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: _FlatSectionHeader(
                                  title: Tk.filterPrice.tr,
                                  activeCount: _hasModifiedPrice ? 1 : 0,
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: context.primary.withValues(
                                    alpha: 0.08,
                                  ),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  isArabic
                                      ? '${currentSliderValues.start.toInt()} - ${currentSliderValues.end.toInt()} ر.ي'
                                      : '${currentSliderValues.start.toInt()} - ${currentSliderValues.end.toInt()} YER',
                                  style: TextStyle(
                                    color: context.primary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          if (_maxBound > _minBound) ...[
                            RangeSlider(
                              values: currentSliderValues,
                              min: _minBound,
                              max: _maxBound,
                              divisions: math.max(
                                1,
                                (_maxBound - _minBound).toInt(),
                              ),
                              activeColor: context.primary,
                              inactiveColor: context.border.withValues(
                                alpha: 0.45,
                              ),
                              labels: RangeLabels(
                              isArabic
                                  ? '${currentSliderValues.start.toInt()} ر.ي'
                                  : '${currentSliderValues.start.toInt()} YER',
                              isArabic
                                  ? '${currentSliderValues.end.toInt()} ر.ي'
                                  : '${currentSliderValues.end.toInt()} YER',
                              ),
                              onChanged: (v) => setState(
                                () => state = state.copyWith(priceRange: v),
                              ),
                            ),
                            if (_maxBound - _minBound >= 20)
                              _PriceQuickPresets(
                                minBound: _minBound,
                                maxBound: _maxBound,
                                current: currentSliderValues,
                                isArabic: isArabic,
                                onSelect: (range) => setState(
                                  () =>
                                      state = state.copyWith(priceRange: range),
                                ),
                              ),
                          ],
                        ],
                      ),
                    ),
                    const _SectionDivider(),

                    // 5. Availability & Sort
                    KeyedSubtree(
                      key: _availabilitySortKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _FlatSectionHeader(
                            title: isArabic
                                ? 'حالة التوفر والعروض'
                                : 'Availability & Deals',
                            activeCount:
                                (state.inStockOnly ? 1 : 0) +
                                (state.discountOnly ? 1 : 0),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              _AvailabilityOptionCard(
                                icon: Icons.check_circle_outline_rounded,
                                title: isArabic
                                    ? 'المتوفر في المخزون فقط'
                                    : 'In Stock Only',
                                count: _activeFacets?.inStockCount,
                                selected: state.inStockOnly,
                                onTap: () => setState(
                                  () => state = state.copyWith(
                                    inStockOnly: !state.inStockOnly,
                                  ),
                                ),
                              ),
                              _AvailabilityOptionCard(
                                icon: Icons.local_offer_outlined,
                                title: isArabic
                                    ? 'العروض والتخفيضات فقط'
                                    : 'On Sale Only',
                                count: widget.facets?.discountsCount,
                                selected: state.discountOnly,
                                onTap: () => setState(
                                  () => state = state.copyWith(
                                    discountOnly: !state.discountOnly,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // =================================================================
            // Sticky Footer
            // =================================================================
            SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsetsDirectional.fromSTEB(18, 12, 18, 14),
                decoration: BoxDecoration(
                  color: context.background,
                  border: Border(
                    top: BorderSide(
                      color: context.border.withValues(alpha: 0.7),
                      width: 1,
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: OutlinedButton(
                        onPressed: _reset,
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(
                            color: activeCount > 0
                                ? context.primary
                                : context.border,
                            width: 1.25,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        child: Text(
                          Tk.filterClear.tr,
                          style: TextStyle(
                            color: activeCount > 0
                                ? context.primary
                                : context.mutedForeground,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 3,
                      child: ElevatedButton(
                        onPressed: () => Navigator.of(context).pop(state),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: context.primary,
                          foregroundColor: context.primaryForeground,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          elevation: 0,
                        ),
                        child: Text(
                          Tk.filterApply.tr,
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 15,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _toggleAttribute(int attrId, int valId) {
    setState(() {
      final map = Map<int, Set<int>>.from(state.selectedAttributes);
      final set = Set<int>.from(map[attrId] ?? const <int>{});
      if (set.contains(valId)) {
        set.remove(valId);
      } else {
        set.add(valId);
      }
      if (set.isEmpty) {
        map.remove(attrId);
      } else {
        map[attrId] = set;
      }
      state = state.copyWith(selectedAttributes: map);
    });
  }
}

class _SectionDivider extends StatelessWidget {
  const _SectionDivider();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Divider(
        height: 1,
        thickness: 0.8,
        color: context.border.withValues(alpha: 0.55),
      ),
    );
  }
}

class _FlatSectionHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final int activeCount;

  const _FlatSectionHeader({
    required this.title,
    this.subtitle,
    this.activeCount = 0,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Flexible(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: context.foreground,
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            if (activeCount > 0) ...[
              const SizedBox(width: 7),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: context.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  '$activeCount',
                  style: TextStyle(
                    color: context.primary,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ],
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 2),
          Text(
            subtitle!,
            style: TextStyle(
              color: context.mutedForeground,
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ],
    );
  }
}

class _QuickJumpPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final int badgeCount;
  final VoidCallback onTap;

  const _QuickJumpPill({
    required this.icon,
    required this.label,
    required this.badgeCount,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final active = badgeCount > 0;
    return Material(
      color: active ? context.primary.withValues(alpha: 0.12) : context.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(99),
        side: BorderSide(
          color: active
              ? context.primary.withValues(alpha: 0.5)
              : context.border.withValues(alpha: 0.7),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 14,
                color: active ? context.primary : context.mutedForeground,
              ),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  color: active ? context.primary : context.foreground,
                  fontSize: 12,
                  fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
              if (active) ...[
                const SizedBox(width: 5),
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: context.primary,
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _AttributeSubheader extends StatelessWidget {
  final String title;
  final int selectedCount;

  const _AttributeSubheader({required this.title, this.selectedCount = 0});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Flexible(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: context.foreground,
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        if (selectedCount > 0) ...[
          const SizedBox(width: 6),
          Text(
            '($selectedCount)',
            style: TextStyle(
              color: context.primary,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ],
    );
  }
}

class _ActiveFilterPill {
  final String label;
  final VoidCallback onRemove;

  const _ActiveFilterPill({required this.label, required this.onRemove});
}

class _SelectedFilterChip extends StatelessWidget {
  final _ActiveFilterPill pill;

  const _SelectedFilterChip({required this.pill});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.primary.withValues(alpha: 0.10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(99),
        side: BorderSide(color: context.primary.withValues(alpha: 0.30)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: pill.onRemove,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(10, 5, 8, 5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                pill.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: context.primary,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.cancel_rounded,
                size: 15,
                color: context.primary.withValues(alpha: 0.85),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PriceQuickPresets extends StatelessWidget {
  final double minBound;
  final double maxBound;
  final RangeValues current;
  final bool isArabic;
  final ValueChanged<RangeValues> onSelect;

  const _PriceQuickPresets({
    required this.minBound,
    required this.maxBound,
    required this.current,
    required this.isArabic,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final span = maxBound - minBound;
    final p1 = (minBound + span * 0.35).roundToDouble();
    final p2 = (minBound + span * 0.70).roundToDouble();

    final presets = [
      (
        label: isArabic
            ? 'حتى ${p1.toInt()} ر.ي'
            : 'Up to ${p1.toInt()} YER',
        range: RangeValues(minBound, p1),
      ),
      (
        label: isArabic
            ? '${p1.toInt()} - ${p2.toInt()} ر.ي'
            : '${p1.toInt()} - ${p2.toInt()} YER',
        range: RangeValues(p1, p2),
      ),
      (
        label: isArabic
            ? 'أكثر من ${p2.toInt()} ر.ي'
            : '${p2.toInt()}+ YER',
        range: RangeValues(p2, maxBound),
      ),
    ];

    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: presets.map((p) {
          final isSelected =
              (current.start - p.range.start).abs() < 1 &&
              (current.end - p.range.end).abs() < 1;
          return Material(
            color: isSelected
                ? context.primary.withValues(alpha: 0.12)
                : context.card,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(99),
              side: BorderSide(
                color: isSelected
                    ? context.primary
                    : context.border.withValues(alpha: 0.65),
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => onSelect(p.range),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                child: Text(
                  p.label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                    color: isSelected
                        ? context.primary
                        : context.mutedForeground,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _AvailabilityOptionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final int? count;
  final bool selected;
  final VoidCallback onTap;

  const _AvailabilityOptionCard({
    required this.icon,
    required this.title,
    required this.selected,
    required this.onTap,
    this.count,
  });

  @override
  Widget build(BuildContext context) {
    final fullLabel = count != null && count! > 0 ? '$title ($count)' : title;

    return Material(
      color: selected ? context.primary : context.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(99),
        side: BorderSide(
          color: selected
              ? context.primary
              : context.border.withValues(alpha: 0.7),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                selected ? Icons.check_circle_rounded : icon,
                size: 17,
                color: selected ? context.primaryForeground : context.primary,
              ),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  fullLabel,
                  style: TextStyle(
                    color: selected
                        ? context.primaryForeground
                        : context.foreground,
                    fontSize: 12.5,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;

  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text.tr,
      style: TextStyle(
        color: context.foreground,
        fontSize: 15.5,
        fontWeight: FontWeight.w900,
      ),
    );
  }
}

class _BrandsLoadingSkeleton extends StatelessWidget {
  const _BrandsLoadingSkeleton();

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: const [
        _SkeletonBox(width: 112, height: 38, radius: 99),
        _SkeletonBox(width: 96, height: 38, radius: 99),
        _SkeletonBox(width: 124, height: 38, radius: 99),
      ],
    );
  }
}

class _SkeletonBox extends StatelessWidget {
  final double? width;
  final double height;
  final double radius;

  const _SkeletonBox({this.width, required this.height, required this.radius});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: context.muted.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

/// قسم تصفح واختيار التصنيفات الهرمية مع حفظ واستعادة مستوى التصفح والتحميل عند الطلب
class _HierarchicalCategoriesSection extends StatefulWidget {
  final List<CategoryFacetItem> categories;
  final Set<int> selected;
  final List<CategoryFacetItem> initialNavigationPath;
  final int? initialCategoryContextId;
  final int resetEpoch;
  final ValueChanged<int> onToggle;
  final ValueChanged<Set<int>>? onBatchUpdate;
  final ValueChanged<List<CategoryFacetItem>>? onNavigationPathChanged;
  final ValueChanged<List<CategoryFacetItem>>? onCategoriesResolved;
  final CategoryChildrenLoader? onLoadCategories;
  final CategoryAncestorsLoader? onResolveCategoryAncestors;

  const _HierarchicalCategoriesSection({
    required this.categories,
    required this.selected,
    required this.initialNavigationPath,
    this.initialCategoryContextId,
    required this.resetEpoch,
    required this.onToggle,
    this.onBatchUpdate,
    this.onNavigationPathChanged,
    this.onCategoriesResolved,
    this.onLoadCategories,
    this.onResolveCategoryAncestors,
  });

  @override
  State<_HierarchicalCategoriesSection> createState() =>
      _HierarchicalCategoriesSectionState();
}

class _HierarchicalCategoriesSectionState
    extends State<_HierarchicalCategoriesSection> {
  final List<CategoryFacetItem> _history = [];
  final Map<int?, List<CategoryFacetItem>> _cache = {};
  final Map<int?, Future<List<CategoryFacetItem>>> _inFlight = {};
  final Map<int?, String> _errors = {};
  bool _isLoading = false;

  CategoryFacetItem? get _currentParent =>
      _history.isNotEmpty ? _history.last : null;

  int? get _currentParentId => _currentParent?.id;

  bool get _isOnDemand => widget.onLoadCategories != null;

  @override
  void initState() {
    super.initState();
    if (widget.initialNavigationPath.isNotEmpty) {
      _history.addAll(widget.initialNavigationPath);
      if (_isOnDemand) {
        _loadLevel(_currentParentId);
      }
    } else if (widget.selected.isNotEmpty) {
      _restoreFromSelectedCategory(widget.selected.first);
    } else if (widget.initialCategoryContextId != null) {
      _restoreFromSelectedCategory(widget.initialCategoryContextId!);
    } else if (_isOnDemand) {
      _loadLevel(null);
    }
  }

  @override
  void didUpdateWidget(covariant _HierarchicalCategoriesSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.resetEpoch != widget.resetEpoch) {
      _history.clear();
      _isLoading = false;
      if (widget.initialCategoryContextId != null) {
        _restoreFromSelectedCategory(widget.initialCategoryContextId!);
      } else if (_isOnDemand && !_cache.containsKey(null)) {
        _loadLevel(null);
      }
    }
  }

  Future<void> _restoreFromSelectedCategory(int categoryId) async {
    if (widget.onResolveCategoryAncestors != null && _isOnDemand) {
      setState(() => _isLoading = true);
      try {
        final ancestors = await widget.onResolveCategoryAncestors!(categoryId);
        if (!mounted) return;
        widget.onCategoriesResolved?.call(ancestors);
        if (ancestors.isNotEmpty) {
          final target = ancestors.last;
          final restored = (target.hasChildren == true)
              ? ancestors
              : (ancestors.length > 1
                    ? ancestors.sublist(0, ancestors.length - 1)
                    : <CategoryFacetItem>[]);
          if (restored.isNotEmpty) {
            setState(() {
              _history
                ..clear()
                ..addAll(restored);
            });
            widget.onNavigationPathChanged?.call(List.unmodifiable(_history));
            await _loadLevel(_currentParentId);
            return;
          }
        }
      } catch (_) {}
      if (mounted) {
        await _loadLevel(null);
      }
      return;
    }

    if (!_isOnDemand && widget.categories.isNotEmpty) {
      final byId = {for (final c in widget.categories) c.id: c};
      final chain = <CategoryFacetItem>[];
      var cursor = byId[categoryId];
      final seen = <int>{};
      while (cursor != null && !seen.contains(cursor.id)) {
        seen.add(cursor.id);
        chain.add(cursor);
        cursor = cursor.parentId != null ? byId[cursor.parentId] : null;
      }
      final ancestors = chain.reversed.toList();
      if (ancestors.isNotEmpty) {
        final target = ancestors.last;
        final hasKids = _hasChildren(target);
        final restored = hasKids
            ? ancestors
            : (ancestors.length > 1
                  ? ancestors.sublist(0, ancestors.length - 1)
                  : <CategoryFacetItem>[]);
        if (restored.isNotEmpty) {
          _history
            ..clear()
            ..addAll(restored);
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              widget.onNavigationPathChanged?.call(List.unmodifiable(_history));
            }
          });
        }
      }
      return;
    }

    if (_isOnDemand) {
      await _loadLevel(null);
    }
  }

  Future<void> _loadLevel(int? parentId) async {
    if (!_isOnDemand) return;

    if (_cache.containsKey(parentId)) {
      if (mounted && _currentParentId == parentId) {
        setState(() {
          _isLoading = false;
          _errors.remove(parentId);
        });
      }
      return;
    }

    final existingFuture = _inFlight[parentId];
    if (existingFuture != null) {
      if (mounted && _currentParentId == parentId) {
        setState(() => _isLoading = true);
      }
      try {
        await existingFuture;
      } catch (_) {}
      if (mounted && _currentParentId == parentId) {
        setState(() => _isLoading = false);
      }
      return;
    }

    if (mounted && _currentParentId == parentId) {
      setState(() {
        _isLoading = true;
        _errors.remove(parentId);
      });
    }

    final future = widget.onLoadCategories!(parentId);
    _inFlight[parentId] = future;

    try {
      final items = await future;
      _cache[parentId] = items;
      _errors.remove(parentId);
      widget.onCategoriesResolved?.call(items);
    } catch (_) {
      _errors[parentId] = 'تعذر تحميل التصنيفات';
    } finally {
      _inFlight.remove(parentId);
      if (mounted && _currentParentId == parentId) {
        setState(() => _isLoading = false);
      }
    }
  }

  Set<int> get _allKnownIds => widget.categories.map((c) => c.id).toSet();

  List<CategoryFacetItem> get _visibleCategories {
    if (_isOnDemand) {
      return _cache[_currentParentId] ?? const [];
    }
    if (_currentParent == null) {
      return widget.categories
          .where(
            (c) => c.parentId == null || !_allKnownIds.contains(c.parentId),
          )
          .toList();
    }
    return widget.categories
        .where((c) => c.parentId == _currentParent!.id)
        .toList();
  }

  bool _hasChildren(CategoryFacetItem cat) {
    if (cat.hasChildren != null) {
      return cat.hasChildren!;
    }
    if (_isOnDemand) {
      return false;
    }
    return widget.categories.any((c) => c.parentId == cat.id);
  }

  void _drillDown(CategoryFacetItem cat) {
    if (!_hasChildren(cat)) return;
    setState(() {
      _history.add(cat);
    });
    widget.onNavigationPathChanged?.call(List.unmodifiable(_history));
    if (_isOnDemand) {
      _loadLevel(cat.id);
    }
  }

  void _goBack() {
    if (_history.isEmpty) return;
    setState(() {
      _history.removeLast();
      _isLoading = false;
    });
    widget.onNavigationPathChanged?.call(List.unmodifiable(_history));
    if (_isOnDemand && !_cache.containsKey(_currentParentId)) {
      _loadLevel(_currentParentId);
    }
  }

  void _jumpTo(int index) {
    setState(() {
      if (index < 0) {
        _history.clear();
      } else if (index < _history.length - 1) {
        _history.removeRange(index + 1, _history.length);
      }
      _isLoading = false;
    });
    widget.onNavigationPathChanged?.call(List.unmodifiable(_history));
    if (_isOnDemand && !_cache.containsKey(_currentParentId)) {
      _loadLevel(_currentParentId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    const forwardIcon = Icons.chevron_right_rounded;
    final items = _visibleCategories;
    final currentError = _errors[_currentParentId];

    return Container(
      decoration: BoxDecoration(
        color: context.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.border.withValues(alpha: 0.65)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_history.isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: context.muted.withValues(alpha: 0.6),
                  border: Border(
                    bottom: BorderSide(
                      color: context.border.withValues(alpha: 0.5),
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    Material(
                      color: context.background,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                        side: BorderSide(
                          color: context.border.withValues(alpha: 0.65),
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: _goBack,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 5,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.arrow_back_rounded,
                                size: 16,
                                color: context.primary,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                isArabic ? 'رجوع' : 'Back',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: context.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        physics: const BouncingScrollPhysics(),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            InkWell(
                              onTap: () => _jumpTo(-1),
                              borderRadius: BorderRadius.circular(6),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 4,
                                ),
                                child: Text(
                                  isArabic ? 'الكل' : 'All',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: context.mutedForeground,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                            for (int i = 0; i < _history.length; i++) ...[
                              Icon(
                                forwardIcon,
                                size: 16,
                                color: context.mutedForeground,
                              ),
                              InkWell(
                                onTap: () => _jumpTo(i),
                                borderRadius: BorderRadius.circular(6),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                    vertical: 4,
                                  ),
                                  child: Text(
                                    _history[i].name,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: i == _history.length - 1
                                          ? context.foreground
                                          : context.mutedForeground,
                                      fontWeight: i == _history.length - 1
                                          ? FontWeight.w800
                                          : FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              Builder(
                builder: (context) {
                  final allChildrenSelected =
                      items.isNotEmpty &&
                      items.every((c) => widget.selected.contains(c.id));
                  final isAllChecked =
                      widget.selected.contains(_currentParent!.id) ||
                      allChildrenSelected;

                  return Material(
                    color: isAllChecked
                        ? context.primary.withValues(alpha: 0.10)
                        : context.background.withValues(alpha: 0.75),
                    child: InkWell(
                      onTap: () {
                        if (widget.onBatchUpdate == null) {
                          widget.onToggle(_currentParent!.id);
                          return;
                        }
                        final next = Set<int>.from(widget.selected);
                        if (isAllChecked) {
                          next.remove(_currentParent!.id);
                          for (final c in items) {
                            next.remove(c.id);
                          }
                        } else {
                          next.add(_currentParent!.id);
                          for (final c in items) {
                            next.add(c.id);
                          }
                        }
                        widget.onBatchUpdate!(next);
                      },
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 46),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          border: Border(
                            bottom: BorderSide(
                              color: context.border.withValues(alpha: 0.5),
                            ),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              isAllChecked
                                  ? Icons.check_box_rounded
                                  : Icons.check_box_outline_blank_rounded,
                              color: isAllChecked
                                  ? context.primary
                                  : context.mutedForeground,
                              size: 20,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                isArabic
                                    ? 'تحديد كل "${_currentParent!.name}" (يشمل الفروع)'
                                    : 'Select all in "${_currentParent!.name}" (includes subcategories)',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: isAllChecked
                                      ? context.primary
                                      : context.foreground,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ],

            AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              child: KeyedSubtree(
                key: ValueKey(
                  'cat_level_${_currentParentId ?? 'root'}_$_isLoading',
                ),
                child: _buildLevelContent(
                  context,
                  isArabic: isArabic,
                  forwardIcon: forwardIcon,
                  items: items,
                  currentError: currentError,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLevelContent(
    BuildContext context, {
    required bool isArabic,
    required IconData forwardIcon,
    required List<CategoryFacetItem> items,
    required String? currentError,
  }) {
    if (_isLoading) {
      return Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: const [
            _SkeletonBox(height: 38, radius: 10),
            SizedBox(height: 8),
            _SkeletonBox(height: 38, radius: 10),
            SizedBox(height: 8),
            _SkeletonBox(height: 38, radius: 10),
          ],
        ),
      );
    }

    if (currentError != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Icon(
              Icons.error_outline_rounded,
              size: 18,
              color: context.destructive,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                isArabic ? currentError : 'Failed to load categories',
                style: TextStyle(fontSize: 12.5, color: context.foreground),
              ),
            ),
            TextButton(
              onPressed: () => _loadLevel(_currentParentId),
              child: Text(
                isArabic ? 'إعادة المحاولة' : 'Retry',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: context.primary,
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (items.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: Center(
          child: Text(
            isArabic ? 'لا توجد تصنيفات فرعية' : 'No subcategories',
            style: TextStyle(fontSize: 12.5, color: context.mutedForeground),
          ),
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (int i = 0; i < items.length; i++) ...[
          if (i > 0)
            Divider(
              height: 1,
              thickness: 0.7,
              color: context.border.withValues(alpha: 0.45),
            ),
          _CategoryListRow(
            cat: items[i],
            isSelected: widget.selected.contains(items[i].id),
            hasChildren: _hasChildren(items[i]),
            forwardIcon: forwardIcon,
            onToggle: () {
              if (widget.onBatchUpdate == null || _currentParent == null) {
                widget.onToggle(items[i].id);
                return;
              }
              final itemId = items[i].id;
              final parentId = _currentParent!.id;
              final next = Set<int>.from(widget.selected);
              final wasParentSelected = next.contains(parentId);
              final hadAnyChildSelected = items.any((c) => next.contains(c.id));

              if (next.contains(itemId) || (wasParentSelected && !hadAnyChildSelected)) {
                if (wasParentSelected && !hadAnyChildSelected) {
                  for (final c in items) {
                    if (c.id != itemId) next.add(c.id);
                  }
                }
                next.remove(itemId);
                next.remove(parentId);
              } else {
                next.add(itemId);
                if (items.isNotEmpty && items.every((c) => next.contains(c.id))) {
                  next.add(parentId);
                }
              }
              widget.onBatchUpdate!(next);
            },
            onDrillDown: () => _drillDown(items[i]),
          ),
        ],
      ],
    );
  }
}

class _CategoryListRow extends StatelessWidget {
  final CategoryFacetItem cat;
  final bool isSelected;
  final bool hasChildren;
  final IconData forwardIcon;
  final VoidCallback onToggle;
  final VoidCallback onDrillDown;

  const _CategoryListRow({
    required this.cat,
    required this.isSelected,
    required this.hasChildren,
    required this.forwardIcon,
    required this.onToggle,
    required this.onDrillDown,
  });

  @override
  Widget build(BuildContext context) {
    final label = cat.name;

    return Material(
      color: isSelected
          ? context.primary.withValues(alpha: 0.08)
          : Colors.transparent,
      child: InkWell(
        onTap: hasChildren ? onDrillDown : onToggle,
        child: Container(
          constraints: const BoxConstraints(minHeight: 46),
          padding: const EdgeInsetsDirectional.fromSTEB(6, 4, 12, 4),
          child: Row(
            children: [
              InkWell(
                onTap: onToggle,
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Icon(
                    isSelected
                        ? Icons.check_box_rounded
                        : Icons.check_box_outline_blank_rounded,
                    size: 20,
                    color: isSelected
                        ? context.primary
                        : context.mutedForeground,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                    color: isSelected ? context.primary : context.foreground,
                  ),
                ),
              ),
              if (hasChildren)
                Icon(forwardIcon, size: 20, color: context.mutedForeground),
            ],
          ),
        ),
      ),
    );
  }
}

/// قسم العلامات التجارية بشرائح عصرية تحتوي شعار/حرف الماركة المميز مع بحث فوري وطيّ ذكي
class _DynamicBrandGridSection extends StatefulWidget {
  final List<BrandFacetItem> brands;
  final Set<int> selected;
  final ValueChanged<int> onToggle;

  const _DynamicBrandGridSection({
    required this.brands,
    required this.selected,
    required this.onToggle,
  });

  @override
  State<_DynamicBrandGridSection> createState() =>
      _DynamicBrandGridSectionState();
}

class _DynamicBrandGridSectionState extends State<_DynamicBrandGridSection> {
  static const int _collapsedLimit = 8;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  bool _expanded = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<BrandFacetItem> get _filteredBrands {
    final sorted = List<BrandFacetItem>.from(widget.brands)
      ..sort((a, b) {
        final aSel = widget.selected.contains(a.id) ? 0 : 1;
        final bSel = widget.selected.contains(b.id) ? 0 : 1;
        if (aSel != bSel) return aSel.compareTo(bSel);

        final aActive = a.docCount > 0 ? 0 : 1;
        final bActive = b.docCount > 0 ? 0 : 1;
        if (aActive != bActive) return aActive.compareTo(bActive);

        return b.docCount.compareTo(a.docCount);
      });

    final q = _searchQuery.trim().toLowerCase();
    if (q.isEmpty) return sorted;
    return sorted.where((b) => b.name.toLowerCase().contains(q)).toList();
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final filtered = _filteredBrands;
    final canCollapse =
        _searchQuery.trim().isEmpty && filtered.length > _collapsedLimit;
    final visible = canCollapse && !_expanded
        ? filtered.take(_collapsedLimit).toList()
        : filtered;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.brands.length > 4) ...[
          Container(
            height: 42,
            decoration: BoxDecoration(
              color: context.card,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: context.border.withValues(alpha: 0.7)),
            ),
            child: TextField(
              controller: _searchController,
              onChanged: (val) => setState(() => _searchQuery = val),
              style: TextStyle(fontSize: 13, color: context.foreground),
              decoration: InputDecoration(
                isDense: true,
                hintText: isArabic
                    ? 'ابحث عن علامة تجارية...'
                    : 'Search brand...',
                hintStyle: TextStyle(
                  fontSize: 12.5,
                  color: context.mutedForeground,
                ),
                prefixIcon: Icon(
                  Icons.search_rounded,
                  size: 18,
                  color: context.mutedForeground,
                ),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded, size: 16),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                        },
                      )
                    : null,
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],

        if (visible.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Center(
              child: Text(
                isArabic
                    ? 'لا توجد علامات تجارية تطابق "$_searchQuery"'
                    : 'No brands matching "$_searchQuery"',
                style: TextStyle(fontSize: 12, color: context.mutedForeground),
              ),
            ),
          )
        else ...[
          Wrap(
            spacing: 8,
            runSpacing: 9,
            children: visible.map((b) {
              final isSelected = widget.selected.contains(b.id);
              return _BrandChipTile(
                brand: b,
                selected: isSelected,
                onTap: () => widget.onToggle(b.id),
              );
            }).toList(),
          ),
          if (canCollapse) ...[
            const SizedBox(height: 10),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Material(
                color: context.muted.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(99),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => setState(() => _expanded = !_expanded),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _expanded
                              ? Icons.keyboard_arrow_up_rounded
                              : Icons.keyboard_arrow_down_rounded,
                          size: 17,
                          color: context.primary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          _expanded
                              ? (isArabic ? 'عرض أقل' : 'Show less')
                              : (isArabic
                                    ? 'عرض باقي العلامات (+${filtered.length - _collapsedLimit})'
                                    : 'Show +${filtered.length - _collapsedLimit} more'),
                          style: TextStyle(
                            color: context.primary,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ],
    );
  }
}

class _BrandChipTile extends StatelessWidget {
  final BrandFacetItem brand;
  final bool selected;
  final VoidCallback onTap;

  const _BrandChipTile({
    required this.brand,
    required this.selected,
    required this.onTap,
  });

  String _monogram(String name) {
    final cleaned = name.trim();
    if (cleaned.isEmpty) return '?';
    final parts = cleaned.split(RegExp(r'\s+'));
    if (parts.length >= 2 && parts[0].isNotEmpty && parts[1].isNotEmpty) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return cleaned.substring(0, math.min(2, cleaned.length)).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final label = brand.name;

    return Material(
      color: selected ? context.primary : context.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: selected
              ? context.primary
              : context.border.withValues(alpha: 0.75),
          width: selected ? 1.5 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(7, 7, 11, 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // شعار العلامة التجارية أو الأحرف الأولى المميزة
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: selected
                      ? context.primaryForeground.withValues(alpha: 0.20)
                      : context.primary.withValues(alpha: 0.08),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                clipBehavior: Clip.antiAlias,
                child: selected
                    ? Icon(
                        Icons.check_rounded,
                        size: 16,
                        color: context.primaryForeground,
                      )
                    : (brand.logoUrl != null && brand.logoUrl!.isNotEmpty)
                    ? Image.network(
                        brand.logoUrl!,
                        width: 28,
                        height: 28,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Text(
                          _monogram(brand.name),
                          style: TextStyle(
                            color: context.primary,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      )
                    : Text(
                        _monogram(brand.name),
                        style: TextStyle(
                          color: context.primary,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w700,
                    color: selected
                        ? context.primaryForeground
                        : context.foreground,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DynamicChoiceWrap extends StatelessWidget {
  final List<AttributeFacetValue> values;
  final Set<int> selected;
  final ValueChanged<int> onToggle;

  const _DynamicChoiceWrap({
    required this.values,
    required this.selected,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: values.map((val) {
        final isSelected = selected.contains(val.id);
        final label = val.name;
        return Material(
          color: isSelected ? context.primary : context.card,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(11),
            side: BorderSide(
              color: isSelected
                  ? context.primary
                  : context.border.withValues(alpha: 0.7),
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => onToggle(val.id),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                  color: isSelected
                      ? context.primaryForeground
                      : context.foreground,
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

class _DynamicColorWrap extends StatelessWidget {
  final List<AttributeFacetValue> values;
  final Set<int> selected;
  final ValueChanged<int> onToggle;

  const _DynamicColorWrap({
    required this.values,
    required this.selected,
    required this.onToggle,
  });

  Color _parseColor(AttributeFacetValue val) {
    final raw = val.colorCode ?? val.value;
    if (raw.startsWith('#')) {
      final clean = raw.replaceAll('#', '').trim();
      if (clean.length == 6) {
        return Color(int.parse('FF$clean', radix: 16));
      } else if (clean.length == 8) {
        return Color(int.parse(clean, radix: 16));
      }
    }
    return Colors.grey;
  }

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: values.map((val) {
        final on = selected.contains(val.id);
        final col = _parseColor(val);
        final label = val.name;

        return Material(
          color: on ? context.primary.withValues(alpha: 0.10) : context.card,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(99),
            side: BorderSide(
              color: on
                  ? context.primary
                  : context.border.withValues(alpha: 0.7),
              width: on ? 1.5 : 1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => onToggle(val.id),
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(7, 6, 11, 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      color: col,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: context.border.withValues(alpha: 0.7),
                      ),
                    ),
                    child: on
                        ? Icon(
                            Icons.check,
                            size: 13,
                            color: col.computeLuminance() > 0.5
                                ? Colors.black
                                : Colors.white,
                          )
                        : null,
                  ),
                  const SizedBox(width: 7),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: on ? FontWeight.w800 : FontWeight.w600,
                      color: on ? context.primary : context.foreground,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

// ============================================================================
// عناصر الواجهة الاحتياطية لوضع التطوير بدون اتصال فقط (AppEnv.enableMockData)
// ============================================================================

class _CategoriesGridResponsive extends StatelessWidget {
  final List<String> categories;
  final Set<int> selected;
  final ValueChanged<int> onToggle;

  const _CategoriesGridResponsive({
    required this.categories,
    required this.selected,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (_, c) {
        final w = c.maxWidth;
        final crossAxisCount = math.max(3, math.min(5, (w / 72).floor()));
        final itemW = (w - (crossAxisCount - 1) * 10) / crossAxisCount;
        final avatar = math.min(56.0, itemW);

        return GridView.builder(
          itemCount: categories.length,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            mainAxisSpacing: 12,
            crossAxisSpacing: 10,
            childAspectRatio: 0.82,
          ),
          itemBuilder: (_, i) {
            final on = selected.contains(i);
            return GestureDetector(
              onTap: () => onToggle(i),
              child: Column(
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: avatar,
                        height: avatar,
                        decoration: BoxDecoration(
                          color: context.card,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: on
                                ? context.primary
                                : context.border.withValues(alpha: 0.65),
                            width: on ? 2 : 1,
                          ),
                        ),
                        child: Icon(
                          Icons.image_outlined,
                          color: context.mutedForeground,
                        ),
                      ),
                      if (on)
                        PositionedDirectional(
                          start: -2,
                          top: -2,
                          child: Container(
                            width: 20,
                            height: 20,
                            decoration: BoxDecoration(
                              color: context.primary,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: context.background,
                                width: 2,
                              ),
                            ),
                            child: Icon(
                              Icons.check,
                              size: 12,
                              color: context.primaryForeground,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    categories[i].tr,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: context.mutedForeground,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _SegmentedControl extends StatelessWidget {
  final String left;
  final String right;
  final int index;
  final ValueChanged<int> onChanged;

  const _SegmentedControl({
    required this.left,
    required this.right,
    required this.index,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    Widget pill(String text, int i) {
      final on = index == i;
      return GestureDetector(
        onTap: () => onChanged(i),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: on
                ? context.primary.withValues(alpha: 0.14)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            text.tr,
            style: TextStyle(
              color: on ? context.primary : context.mutedForeground,
              fontWeight: FontWeight.w800,
              fontSize: 12,
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: context.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.border.withValues(alpha: 0.65)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [pill(left, 0), pill(right, 1)],
      ),
    );
  }
}

class _ChoiceWrap extends StatelessWidget {
  final List<String> items;
  final int selectedIndex;
  final ValueChanged<int> onTap;
  final double minItemWidth;

  const _ChoiceWrap({
    required this.items,
    required this.selectedIndex,
    required this.onTap,
    required this.minItemWidth,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (_, c) {
        final w = c.maxWidth;
        final maxPerRow = math.max(
          3,
          math.min(items.length, (w / (minItemWidth + 14)).floor()),
        );
        final itemWidth = (w - (maxPerRow - 1) * 10) / maxPerRow;

        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: List.generate(items.length, (i) {
            final on = i == selectedIndex;
            return GestureDetector(
              onTap: () => onTap(i),
              child: Container(
                width: itemWidth,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: on
                      ? context.primary.withValues(alpha: 0.08)
                      : context.card,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: on
                        ? context.primary
                        : context.border.withValues(alpha: 0.65),
                  ),
                ),
                child: Text(
                  items[i],
                  style: TextStyle(
                    color: on ? context.primary : context.mutedForeground,
                    fontWeight: FontWeight.w900,
                    fontSize: 12,
                  ),
                ),
              ),
            );
          }),
        );
      },
    );
  }
}

class _ColorWrap extends StatelessWidget {
  final List<Color> colors;
  final int selectedIndex;
  final ValueChanged<int> onTap;

  const _ColorWrap({
    required this.colors,
    required this.selectedIndex,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: List.generate(colors.length, (i) {
        final on = i == selectedIndex;
        return GestureDetector(
          onTap: () => onTap(i),
          child: Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: colors[i],
              shape: BoxShape.circle,
              border: Border.all(
                color: on
                    ? context.primary
                    : context.border.withValues(alpha: 0.35),
                width: on ? 2.2 : 1,
              ),
            ),
            child: on
                ? const Icon(Icons.check, size: 16, color: Colors.white)
                : null,
          ),
        );
      }),
    );
  }
}

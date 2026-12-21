import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/di/core_providers.dart';
import 'package:rwnaqk_frontend/core/routing/app_nav.dart';
import 'package:rwnaqk_frontend/core/services/firebase/firebase_analytics_service.dart';
import 'package:rwnaqk_frontend/core/utils/app_filter_utils.dart';
import 'package:rwnaqk_frontend/modules/catalog/controllers/products_listing_service.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/filter_facets_model.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/repositories/products_repository.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/app_filter_sheet.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_product_item.dart';
import 'package:rwnaqk_frontend/modules/search/controllers/search_history_storage.dart';
import 'package:rwnaqk_frontend/modules/search/controllers/search_service.dart';
import 'package:rwnaqk_frontend/modules/search/controllers/search_suggestions_service.dart';
import 'package:rwnaqk_frontend/modules/search/models/search_state.dart';
import 'package:rwnaqk_frontend/modules/search/models/search_suggestion_item.dart';
import 'package:rwnaqk_frontend/modules/search/utils/arabic_normalizer.dart';
import 'package:rwnaqk_frontend/routes/app_routes.dart';

/// موفر خدمة البحث النقي [SearchService]
final searchServiceProvider = Provider<SearchService>((ref) {
  return SearchService();
});

/// موفر التخزين المحلي لسجل البحث [ISearchHistoryStorage]
final searchHistoryStorageProvider = Provider<ISearchHistoryStorage>((ref) {
  return const SharedPrefsSearchHistoryStorage();
});

/// موفر اقتراحات البحث الديناميكية من الخادم [ISearchSuggestionsDataSource]
final searchSuggestionsDataSourceProvider =
    Provider<ISearchSuggestionsDataSource>((ref) {
  return ApiSearchSuggestionsDataSource(
    apiClient: ref.watch(apiClientProvider),
  );
});

/// موفر حالة البحث الرئيسي بالمتجر [productSearchProvider]
final productSearchProvider =
    NotifierProvider<ProductSearchNotifier, SearchState>(
  ProductSearchNotifier.new,
);

/// موفر اقتراحات وسجل البحث [searchSuggestionsProvider]
final searchSuggestionsProvider = Provider<List<String>>((ref) {
  final state = ref.watch(productSearchProvider);
  final q = ArabicNormalizer.normalize(state.query);
  if (q.isEmpty) {
    return state.recommendations;
  }
  final seen = <String>{};
  final merged = <String>[];
  void addIfMatch(String raw, {bool requireContains = true}) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return;
    final key = ArabicNormalizer.normalize(trimmed);
    if (requireContains && !key.contains(q)) return;
    if (seen.add(key)) {
      merged.add(trimmed);
    }
  }

  for (final item in state.history) {
    addIfMatch(item);
  }
  for (final item in state.liveSuggestions) {
    addIfMatch(item, requireContains: false);
  }
  for (final item in state.recommendations) {
    addIfMatch(item);
  }
  return merged;
});

/// موفر اقتراحات البحث المختلطة والمنظمة [structuredSearchSuggestionsProvider]
/// يدمج سجل البحث المطابق محلياً مع الاقتراحات المختلطة القادمة من الخادم دون كسر الترتيب أو التكرار.
final structuredSearchSuggestionsProvider =
    Provider<List<SearchSuggestionItem>>((ref) {
  final state = ref.watch(productSearchProvider);
  final q = ArabicNormalizer.normalize(state.query);
  if (q.isEmpty) {
    return state.recommendations
        .map(SearchSuggestionItem.fromLegacyString)
        .toList(growable: false);
  }

  final seen = <String>{};
  final merged = <SearchSuggestionItem>[];

  void addItem(SearchSuggestionItem item) {
    if (item.name.trim().isEmpty) return;
    if (seen.add(item.dedupeKey)) {
      merged.add(item);
    }
  }

  for (final raw in state.history) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) continue;
    if (ArabicNormalizer.normalize(trimmed).contains(q)) {
      addItem(SearchSuggestionItem.fromLegacyString(trimmed));
    }
  }

  for (final item in state.structuredSuggestions) {
    addItem(item);
  }

  if (state.structuredSuggestions.isEmpty) {
    for (final raw in state.recommendations) {
      final trimmed = raw.trim();
      if (trimmed.isEmpty) continue;
      if (ArabicNormalizer.normalize(trimmed).contains(q)) {
        addItem(SearchSuggestionItem.fromLegacyString(trimmed));
      }
    }
  }

  return merged;
});

/// متحكم البحث المتكامل المعتمد على Riverpod 3 مع إلغاء الطلبات المتتالية ومكافحة التردد (Debounce)
class ProductSearchNotifier extends Notifier<SearchState> {
  IProductsRepository get _repo => ref.read(productsRepositoryProvider);
  SearchService get _service => ref.read(searchServiceProvider);
  ISearchHistoryStorage get _historyStorage =>
      ref.read(searchHistoryStorageProvider);
  ISearchSuggestionsDataSource get _suggestionsApi =>
      ref.read(searchSuggestionsDataSourceProvider);

  Timer? _debounce;
  CancelToken? _cancelToken;
  CancelToken? _suggestionsCancelToken;
  int _searchSequence = 0;
  int _suggestionsSequence = 0;
  bool _historyMutatedByUser = false;
  bool _disposed = false;

  @override
  SearchState build() {
    _disposed = false;
    ref.onDispose(() {
      _disposed = true;
      _debounce?.cancel();
      _cancelToken?.cancel();
      _suggestionsCancelToken?.cancel();
    });

    Future.microtask(() async {
      if (_disposed) return;
      await Future.wait([
        _loadPersistedHistory(),
        _loadDynamicRecommendations(),
        _loadDiscoverProducts(),
      ]);
    });

    return SearchState.initial();
  }

  Future<void> _loadPersistedHistory() async {
    try {
      final saved = await _historyStorage.load();
      if (!_disposed && !_historyMutatedByUser && saved.isNotEmpty) {
        state = state.copyWith(history: saved);
      }
    } catch (_) {}
  }

  Future<void> _loadDynamicRecommendations() async {
    try {
      final recs = await _suggestionsApi.fetchSuggestions(limit: 10);
      if (!_disposed && recs.isNotEmpty) {
        state = state.copyWith(recommendations: recs);
      }
    } catch (_) {}
  }

  Future<void> _loadDiscoverProducts() async {
    try {
      final prods = await _repo.getProducts(limit: 10, sort: ListingSort.popular);
      if (!_disposed) {
        state = state.copyWith(discover: prods);
      }
    } catch (_) {}
  }

  /// الاستجابة لتغيير نص البحث مع إلغاء الطلبات المعلقة فوراً ومؤقت Debounce
  void onQueryChanged(String text) {
    final trimmed = text.trim();

    _debounce?.cancel();

    // 1. إلغاء أي طلب شبكة معلق فوراً بمجرد كتابة حرف جديد لمنع السباق الزمني
    _cancelToken?.cancel('Superseded by user typing: $trimmed');
    _cancelToken = null;
    _suggestionsCancelToken?.cancel('Superseded by user typing: $trimmed');
    _suggestionsCancelToken = null;

    // 2. زيادة التسلسل فوراً لإبطال أي استجابة قيد الوصول قبل انقضاء المؤقت
    final nextSeq = ++_searchSequence;
    final nextSuggestionsSeq = ++_suggestionsSequence;
    state = state.copyWith(
      query: text,
      searchSequence: nextSeq,
    );

    if (trimmed.isEmpty) {
      state = state.copyWith(
        liveSuggestions: const [],
        structuredSuggestions: const [],
        results: const [],
        isLoading: false,
        isLoadingMore: false,
        currentPage: 1,
        lastPage: 1,
        totalResults: 0,
        hasMore: false,
        hasSearched: false,
        errorMessage: () => null,
      );
      return;
    }

    // الحد الأدنى لطول الاقتراحات الحية حرفان لمنع الطلبات غير المفيدة
    if (trimmed.length < ApiSearchSuggestionsDataSource.minQueryLength) {
      state = state.copyWith(
        liveSuggestions: const [],
        structuredSuggestions: const [],
      );
      return;
    }

    // أثناء الكتابة نجلب اقتراحات خفيفة فقط بدون تنفيذ بحث كامل على كل حرف
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (_disposed) return;
      _fetchLiveSuggestions(trimmed, nextSuggestionsSeq);
    });
  }

  /// إرسال البحث فوراً عند الضغط على Enter / Submit
  void onSubmitted(String text, {bool navigateToResults = true}) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;

    _debounce?.cancel();
    state = state.copyWith(query: trimmed);
    _commitToHistory(trimmed);
    _executeSearch(trimmed);
    if (navigateToResults) {
      _openResultsScreenIfNeeded();
    }
  }

  void submitSearch(String query, {bool navigateToResults = true}) =>
      onSubmitted(query, navigateToResults: navigateToResults);

  /// فتح نافذة الفلاتر الديناميكية وتطبيقها على استعلام البحث الحالي
  Future<void> openFilters([BuildContext? context]) async {
    final ctx = context ?? AppNav.navigatorKey.currentContext;
    if (ctx == null) {
      AppNav.toNamed(AppRoutes.listing);
      return;
    }
    CancelToken? facetsCancelToken;
    AppFilterResult? result;
    try {
      result = await showModalBottomSheet<AppFilterResult>(
        context: ctx,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => AppFilterSheet(
          initial: state.filterResult,
          facets: state.facets,
          onLoadCategories: (parentId) => AppFilterUtils.loadCategoryLevel(
            _repo,
            parentId,
            facetCounts: state.facets?.categories,
          ),
          onResolveCategoryAncestors: (categoryId) =>
              AppFilterUtils.loadCategoryAncestors(
            _repo,
            categoryId,
            facetCounts: state.facets?.categories,
          ),
          onLoadBrands: (query) => AppFilterUtils.loadBrands(
            _repo,
            search: query,
          ),
          onLoadFacets: (categoryId) async {
            facetsCancelToken?.cancel();
            final token = CancelToken();
            facetsCancelToken = token;
            final res = await _repo.getProductsWithFacets(
              page: 1,
              limit: 1,
              categoryId: categoryId?.toString(),
              search: state.query.trim().isNotEmpty ? state.query.trim() : null,
              skipFacets: false,
              cancelToken: token,
            );
            return res.facets;
          },
        ),
      );
    } finally {
      facetsCancelToken?.cancel();
    }

    if (result != null) {
      setFilter(result);
    }
  }

  /// تطبيق فلاتر البحث مع الحفاظ على نص البحث
  void setFilter(AppFilterResult? filter) {
    final count = filter != null
        ? AppFilterUtils.countActive(filter, state.facets?.priceRange)
        : 0;
    state = state.copyWith(
      filterResult: () => filter,
      activeFilters: count,
    );
    if (state.query.trim().isNotEmpty) {
      _executeSearch(state.query.trim());
    }
  }

  /// إعادة تعيين الفلاتر مع الحفاظ على نص البحث
  void clearFilters() {
    state = state.copyWith(
      filterResult: () => null,
      activeFilters: 0,
    );
    if (state.query.trim().isNotEmpty) {
      _executeSearch(state.query.trim());
    }
  }

  /// اختيار اقتراح أو عنصر من السجل
  void onTapChip(String text, {String source = 'suggestion'}) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;

    _logAnalyticsSafe(() => FirebaseAnalyticsService.instance.logCustomEvent(
          name: 'search_suggestion_selected',
          parameters: {
            'search_term': trimmed,
            'source': source,
          },
        ));

    _debounce?.cancel();
    state = state.copyWith(query: trimmed);
    _commitToHistory(trimmed);
    _executeSearch(trimmed);
    _openResultsScreenIfNeeded();
  }

  /// اختيار اقتراح منظم (منتج / فئة / ماركة / وسم / نص بحث) مع تنقل مباشر وتسجيل Analytics.
  void onSelectSuggestionItem(SearchSuggestionItem item) {
    final trimmed = item.name.trim();
    if (trimmed.isEmpty) return;

    final params = <String, Object>{
      'type': item.type.name,
      if (item.id != null) 'id': item.id!,
    };
    _logAnalyticsSafe(
      () => FirebaseAnalyticsService.instance.logCustomEvent(
        name: 'search_suggestion_selected',
        parameters: params,
      ),
    );

    _debounce?.cancel();

    if (item.isStructured) {
      switch (item.type) {
        case SearchSuggestionType.product:
          _commitToHistory(trimmed);
          AppNav.toNamed(
            AppRoutes.product,
            arguments: {
              'id': item.id.toString(),
              'productId': item.id.toString(),
            },
          );
          return;

        case SearchSuggestionType.category:
          _commitToHistory(trimmed);
          AppNav.toNamed(
            AppRoutes.listing,
            arguments: {
              'title': trimmed,
              'source': 'category_${item.id}',
              'categoryId': item.id.toString(),
            },
          );
          return;

        case SearchSuggestionType.brand:
          _commitToHistory(trimmed);
          AppNav.toNamed(
            AppRoutes.listing,
            arguments: {
              'title': trimmed,
              'source': 'brand_${item.id}',
              'brandId': item.id,
            },
          );
          return;

        case SearchSuggestionType.tag:
          state = state.copyWith(query: trimmed);
          _commitToHistory(trimmed);
          _executeSearch(trimmed);
          _openResultsScreenIfNeeded();
          return;

        case SearchSuggestionType.query:
          break;
      }
    }

    state = state.copyWith(query: trimmed);
    _commitToHistory(trimmed);
    _executeSearch(trimmed);
    _openResultsScreenIfNeeded();
  }

  /// تفريغ سجل البحث
  void clearHistory() {
    _historyMutatedByUser = true;
    state = state.copyWith(history: const []);
    _historyStorage.clear();
  }

  /// حذف عنصر محدد من سجل البحث
  void removeHistoryItem(String item) {
    _historyMutatedByUser = true;
    final updated = state.history.where((e) => e != item).toList();
    state = state.copyWith(history: updated);
    _historyStorage.save(updated);
  }

  /// تفريغ النص ومسح النتائج والفلاتر فوراً
  void clearQuery() {
    _debounce?.cancel();
    _cancelToken?.cancel();
    _cancelToken = null;
    _suggestionsCancelToken?.cancel();
    _suggestionsCancelToken = null;
    state = state.copyWith(
      query: '',
      liveSuggestions: const [],
      structuredSuggestions: const [],
      results: const [],
      isLoading: false,
      isLoadingMore: false,
      currentPage: 1,
      lastPage: 1,
      totalResults: 0,
      hasMore: false,
      hasSearched: false,
      filterResult: () => null,
      activeFilters: 0,
      facets: () => null,
      errorMessage: () => null,
    );
  }

  /// فتح صفحة تفاصيل المنتج
  void openProduct(HomeProductItem item) {
    final currentQuery = state.query.trim();
    if (state.hasSearched && currentQuery.isNotEmpty) {
      _logAnalyticsSafe(() => FirebaseAnalyticsService.instance.logCustomEvent(
            name: 'search_result_opened',
            parameters: {
              'search_term': currentQuery,
              'item_id': item.id,
            },
          ));
    }

    final isSale = (item.discountPercent ?? 0) > 0;
    AppNav.toNamed(
      AppRoutes.product,
      arguments: {
        'item': item,
        'forceSale': isSale,
      },
    );
  }

  /// إضافة النص إلى سجل البحث بطريقة فريدة وحفظه محلياً
  void _commitToHistory(String text) {
    _historyMutatedByUser = true;
    final updated = _service.commitToHistory(
      currentHistory: state.history,
      query: text,
    );
    state = state.copyWith(history: updated);
    _historyStorage.save(updated);
  }

  Future<void> _fetchLiveSuggestions(String query, int seq) async {
    if (_disposed) return;
    _suggestionsCancelToken?.cancel('Superseded by newer suggestion query');
    _suggestionsCancelToken = CancelToken();

    try {
      final items = await _suggestionsApi.fetchStructuredSuggestions(
        query: query,
        limit: 10,
        cancelToken: _suggestionsCancelToken,
      );
      if (!_disposed && seq == _suggestionsSequence) {
        state = state.copyWith(
          structuredSuggestions: items,
          liveSuggestions: items.map((e) => e.name).toList(growable: false),
        );
      }
    } catch (_) {}
  }

  /// تحميل الصفحة التالية من نتائج البحث مع منع التكرار وتجاهل الطلبات القديمة.
  Future<void> loadMore() async {
    final query = state.query.trim();
    if (_disposed ||
        query.isEmpty ||
        !state.hasSearched ||
        state.isLoading ||
        state.isLoadingMore ||
        !state.hasMore) {
      return;
    }

    final nextPage = state.currentPage + 1;
    final currentSequence = _searchSequence;
    _cancelToken?.cancel('Superseded by loadMore page $nextPage');
    final token = CancelToken();
    _cancelToken = token;

    state = state.copyWith(isLoadingMore: true);

    try {
      final double? minPrice = state.filterResult?.priceRange.start;
      final double? maxPrice = state.filterResult?.priceRange.end;
      final categoryId = (state.filterResult?.selectedCategories.isNotEmpty == true)
          ? state.filterResult!.selectedCategories.first.toString()
          : null;
      final brandIds = state.filterResult?.selectedBrandIds.toList();
      final attributes = state.filterResult?.selectedAttributes.map(
        (key, value) => MapEntry(key, value.toList()),
      );
      final inStock = state.filterResult?.inStockOnly == true ? true : null;
      final minDiscount = state.filterResult?.discountOnly == true ? 1.0 : null;

      final envelope = await _repo.getProductsWithFacets(
        page: nextPage,
        limit: 20,
        sort: ListingSort.relevance,
        minPrice: minPrice,
        maxPrice: maxPrice,
        categoryId: categoryId,
        brandIds: brandIds,
        attributes: attributes,
        inStock: inStock,
        minDiscount: minDiscount,
        search: query,
        skipFacets: true,
        cancelToken: token,
      );

      if (_disposed || currentSequence != _searchSequence) {
        return;
      }

      final existingIds = state.results.map((e) => e.id).toSet();
      final uniqueNewItems = envelope.items
          .where((item) => existingIds.add(item.id))
          .toList(growable: false);

      final mergedResults = [
        ...state.results,
        ...uniqueNewItems,
      ];
      final pageMeta = envelope.pagination;
      final total = pageMeta.total > 0 ? pageMeta.total : mergedResults.length;
      final effectiveLastPage = pageMeta.lastPage > 0 ? pageMeta.lastPage : nextPage;
      final hasMore = nextPage < effectiveLastPage && envelope.items.isNotEmpty;

      state = state.copyWith(
        results: mergedResults,
        currentPage: pageMeta.currentPage > 0 ? pageMeta.currentPage : nextPage,
        lastPage: effectiveLastPage,
        totalResults: total,
        hasMore: hasMore,
        isLoadingMore: false,
      );
    } catch (err) {
      if (err is DioException && CancelToken.isCancel(err)) {
        return;
      }
      if (!_disposed && currentSequence == _searchSequence) {
        state = state.copyWith(isLoadingMore: false);
      }
    }
  }

  /// تنفيذ البحث مع إدارة التوكن والتسلسل وحماية الاستجابات المتأخرة
  Future<void> _executeSearch(String query) async {
    // 1. إلغاء أي طلب شبكة معلق مسبقاً
    _cancelToken?.cancel('New search query triggered: $query');
    _cancelToken = CancelToken();

    final currentSequence = ++_searchSequence;
    state = state.copyWith(
      results: const [],
      isLoading: true,
      isLoadingMore: false,
      currentPage: 1,
      lastPage: 1,
      totalResults: 0,
      hasMore: false,
      hasSearched: true,
      searchSequence: currentSequence,
      errorMessage: () => null,
    );

    try {
      final double? minPrice = state.filterResult?.priceRange.start;
      final double? maxPrice = state.filterResult?.priceRange.end;
      final categoryId = (state.filterResult?.selectedCategories.isNotEmpty == true)
          ? state.filterResult!.selectedCategories.first.toString()
          : null;
      final brandIds = state.filterResult?.selectedBrandIds.toList();
      final attributes = state.filterResult?.selectedAttributes.map(
        (key, value) => MapEntry(key, value.toList()),
      );
      final inStock = state.filterResult?.inStockOnly == true ? true : null;
      final minDiscount = state.filterResult?.discountOnly == true ? 1.0 : null;

      ProductsEnvelopeResult envelope;
      try {
        envelope = await _repo.getProductsWithFacets(
          page: 1,
          limit: 20,
          sort: ListingSort.relevance,
          minPrice: minPrice,
          maxPrice: maxPrice,
          categoryId: categoryId,
          brandIds: brandIds,
          attributes: attributes,
          inStock: inStock,
          minDiscount: minDiscount,
          search: query,
          categoryFacetsMode: 'roots',
          skipFacets: false,
          cancelToken: _cancelToken,
        );
      } catch (repoErr) {
        if (repoErr is DioException && CancelToken.isCancel(repoErr)) {
          // تم الإلغاء عمداً بسبب كتابة استعلام جديد - نتجاهله بأمان
          return;
        }
        // لا نعرض بيانات وهمية مطلقاً عند انقطاع الشبكة أو حدوث خطأ بالسيرفر
        envelope = const ProductsEnvelopeResult(
          items: [],
          pagination: PaginationMeta(),
        );
      }

      // 3. رفض الاستجابة المتأخرة إذا تم بدء استعلام أحدث أثناء التنفيذ (Stale Query Rejection)
      if (currentSequence != _searchSequence) {
        return;
      }

      final pageMeta = envelope.pagination;
      final total = pageMeta.total > 0 ? pageMeta.total : envelope.items.length;
      final effectiveCurrentPage = pageMeta.currentPage > 0 ? pageMeta.currentPage : 1;
      final effectiveLastPage = pageMeta.lastPage > 0 ? pageMeta.lastPage : 1;
      final hasMore = effectiveCurrentPage < effectiveLastPage && envelope.items.isNotEmpty;

      state = state.copyWith(
        results: envelope.items,
        facets: () => envelope.facets ?? state.facets,
        currentPage: effectiveCurrentPage,
        lastPage: effectiveLastPage,
        totalResults: total,
        hasMore: hasMore,
        isLoading: false,
        isLoadingMore: false,
        errorMessage: () => null,
      );

      _logAnalyticsSafe(
        () => FirebaseAnalyticsService.instance.logSearch(searchTerm: query),
      );
      if (envelope.items.isEmpty) {
        _logAnalyticsSafe(
          () => FirebaseAnalyticsService.instance.logCustomEvent(
            name: 'search_zero_results',
            parameters: {'search_term': query},
          ),
        );
      }
    } catch (e) {
      if (currentSequence == _searchSequence) {
        state = state.copyWith(
          isLoading: false,
          errorMessage: () => 'Search failed',
        );
      }
    }
  }

  void _logAnalyticsSafe(Future<void> Function() action) {
    try {
      unawaited(action().catchError((Object _) {}));
    } catch (_) {}
  }

  void _openResultsScreenIfNeeded() {
    try {
      if (AppNav.currentRoute == AppRoutes.searchResults) {
        return;
      }
      if (AppNav.navigatorKey.currentState != null) {
        AppNav.toNamed(AppRoutes.searchResults);
      }
    } catch (_) {
      // In headless unit tests without a navigation key, ignore navigation
    }
  }
}

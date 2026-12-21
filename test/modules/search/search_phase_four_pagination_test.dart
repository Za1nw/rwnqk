import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/core/di/core_providers.dart';
import 'package:rwnaqk_frontend/modules/catalog/controllers/products_listing_service.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/filter_facets_model.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/repositories/products_repository.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_product_item.dart';
import 'package:rwnaqk_frontend/modules/search/controllers/search_history_storage.dart';
import 'package:rwnaqk_frontend/modules/search/controllers/search_suggestions_service.dart';
import 'package:rwnaqk_frontend/modules/search/models/search_suggestion_item.dart';
import 'package:rwnaqk_frontend/modules/search/providers/search_providers.dart';
import 'package:rwnaqk_frontend/modules/search/views/search_results_view.dart';

class _NoopHistory implements ISearchHistoryStorage {
  @override
  Future<void> clear() async {}
  @override
  Future<List<String>> load() async => const [];
  @override
  Future<void> save(List<String> items) async {}
}

class _NoopSuggestions implements ISearchSuggestionsDataSource {
  @override
  Future<List<String>> fetchSuggestions({
    String? query,
    int limit = 10,
    CancelToken? cancelToken,
  }) async =>
      const [];
  @override
  Future<List<SearchSuggestionItem>> fetchStructuredSuggestions({
    String? query,
    int limit = 10,
    CancelToken? cancelToken,
  }) async =>
      const [];
}

class _PaginatedFakeRepo implements IProductsRepository {
  final List<Map<String, dynamic>> calls = [];
  Completer<ProductsEnvelopeResult>? pendingCompleter;

  @override
  Future<List<HomeProductItem>> getProducts({
    int seed = 1,
    int limit = 10,
    ListingSort sort = ListingSort.newest,
    double? minPrice,
    double? maxPrice,
    String? categoryId,
    String? search,
    bool? isFeatured,
    bool? isFlashSale,
    CancelToken? cancelToken,
  }) async =>
      const [];

  @override
  Future<ProductsEnvelopeResult> getProductsWithFacets({
    int page = 1,
    int limit = 10,
    ListingSort sort = ListingSort.newest,
    double? minPrice,
    double? maxPrice,
    String? categoryId,
    List<int>? brandIds,
    Map<int, List<int>>? attributes,
    bool? inStock,
    double? minDiscount,
    double? maxDiscount,
    bool skipFacets = false,
    String? search,
    bool? isFeatured,
    bool? isFlashSale,
    String? categoryFacetsMode,
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) async {
    calls.add({
      'page': page,
      'skipFacets': skipFacets,
      'search': search,
      'sort': sort,
    });

    if (pendingCompleter != null) {
      return pendingCompleter!.future;
    }

    if (page == 1) {
      return const ProductsEnvelopeResult(
        items: [
          HomeProductItem(id: '1', title: 'Item 1', price: 10, imageUrl: ''),
          HomeProductItem(id: '2', title: 'Item 2', price: 20, imageUrl: ''),
        ],
        pagination: PaginationMeta(
          currentPage: 1,
          lastPage: 2,
          perPage: 2,
          total: 42,
        ),
      );
    }

    // Include duplicate id '2' to verify deduplication.
    return const ProductsEnvelopeResult(
      items: [
        HomeProductItem(id: '2', title: 'Item 2 dup', price: 20, imageUrl: ''),
        HomeProductItem(id: '3', title: 'Item 3', price: 30, imageUrl: ''),
      ],
      pagination: PaginationMeta(
        currentPage: 2,
        lastPage: 2,
        perPage: 2,
        total: 42,
      ),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('loads page 1 with pagination.total, appends deduplicated page 2 with skipFacets=true, and stops when hasMore=false',
      () async {
    final repo = _PaginatedFakeRepo();
    final container = ProviderContainer(
      overrides: [
        searchHistoryStorageProvider.overrideWithValue(_NoopHistory()),
        searchSuggestionsDataSourceProvider.overrideWithValue(_NoopSuggestions()),
        productsRepositoryProvider.overrideWithValue(repo),
      ],
    );
    addTearDown(container.dispose);

    final notifier = container.read(productSearchProvider.notifier);
    notifier.submitSearch('حذاء', navigateToResults: false);
    await Future<void>.delayed(const Duration(milliseconds: 20));

    var s = container.read(productSearchProvider);
    expect(s.results.map((e) => e.id).toList(), ['1', '2']);
    expect(s.totalResults, 42);
    expect(s.currentPage, 1);
    expect(s.hasMore, isTrue);
    expect(repo.calls.last['skipFacets'], isFalse);

    await notifier.loadMore();
    s = container.read(productSearchProvider);
    expect(s.results.map((e) => e.id).toList(), ['1', '2', '3']);
    expect(s.currentPage, 2);
    expect(s.hasMore, isFalse);
    expect(s.isLoadingMore, isFalse);
    expect(repo.calls.last['page'], 2);
    expect(repo.calls.last['skipFacets'], isTrue);

    // Calling loadMore again when hasMore=false does nothing
    final callsBefore = repo.calls.length;
    await notifier.loadMore();
    expect(repo.calls.length, callsBefore);
  });

  test('new query resets pagination and ignores stale loadMore response',
      () async {
    final repo = _PaginatedFakeRepo();
    final container = ProviderContainer(
      overrides: [
        searchHistoryStorageProvider.overrideWithValue(_NoopHistory()),
        searchSuggestionsDataSourceProvider.overrideWithValue(_NoopSuggestions()),
        productsRepositoryProvider.overrideWithValue(repo),
      ],
    );
    addTearDown(container.dispose);

    final notifier = container.read(productSearchProvider.notifier);
    notifier.submitSearch('حذاء', navigateToResults: false);
    await Future<void>.delayed(const Duration(milliseconds: 20));

    final staleCompleter = Completer<ProductsEnvelopeResult>();
    repo.pendingCompleter = staleCompleter;
    final loadMoreFuture = notifier.loadMore();
    expect(container.read(productSearchProvider).isLoadingMore, isTrue);

    // User submits a brand new query while loadMore is in flight
    repo.pendingCompleter = null;
    notifier.submitSearch('ساعة', navigateToResults: false);
    await Future<void>.delayed(const Duration(milliseconds: 20));

    // Late stale response resolves -> must NOT corrupt new query results
    staleCompleter.complete(const ProductsEnvelopeResult(
      items: [
        HomeProductItem(id: '999', title: 'Stale Item', price: 99, imageUrl: ''),
      ],
      pagination: PaginationMeta(currentPage: 2, lastPage: 2, total: 99),
    ));
    await loadMoreFuture;

    final s = container.read(productSearchProvider);
    expect(s.query, 'ساعة');
    expect(s.results.map((e) => e.id).toList(), ['1', '2']);
    expect(s.currentPage, 1);
    expect(s.isLoadingMore, isFalse);
  });

  testWidgets('SearchResultsScreen displays pagination.total and load more button',
      (tester) async {
    final repo = _PaginatedFakeRepo();
    final container = ProviderContainer(
      overrides: [
        searchHistoryStorageProvider.overrideWithValue(_NoopHistory()),
        searchSuggestionsDataSourceProvider.overrideWithValue(_NoopSuggestions()),
        productsRepositoryProvider.overrideWithValue(repo),
      ],
    );
    addTearDown(container.dispose);

    await tester.binding.setSurfaceSize(const Size(360, 780));
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: SearchResultsScreen(),
          ),
        ),
      ),
    );

    container
        .read(productSearchProvider.notifier)
        .submitSearch('حذاء', navigateToResults: false);
    await tester.pumpAndSettle();

    expect(find.text('42'), findsOneWidget);
    expect(find.text('عرض المزيد'), findsOneWidget);

    await tester.tap(find.text('عرض المزيد'));
    await tester.pumpAndSettle();

    expect(find.text('Item 3'), findsOneWidget);
    expect(find.text('عرض المزيد'), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.binding.setSurfaceSize(null);
  });
}

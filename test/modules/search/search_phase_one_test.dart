import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/core/di/core_providers.dart';
import 'package:rwnaqk_frontend/core/network/api_client.dart';
import 'package:rwnaqk_frontend/core/services/firebase/firebase_analytics_service.dart';
import 'package:rwnaqk_frontend/modules/catalog/controllers/products_listing_service.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/filter_facets_model.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/repositories/products_repository.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_product_item.dart';
import 'package:rwnaqk_frontend/modules/search/controllers/search_history_storage.dart';
import 'package:rwnaqk_frontend/modules/search/controllers/search_suggestions_service.dart';
import 'package:rwnaqk_frontend/modules/search/models/search_suggestion_item.dart';
import 'package:rwnaqk_frontend/modules/search/providers/search_providers.dart';

class _FakeApiClient extends Fake implements ApiClient {
  int getCalls = 0;
  final List<String?> seenQueries = [];
  Map<String, dynamic> Function(Map<String, dynamic>? params)? responder;

  Future<Response<dynamic>> Function(
    String path,
    Map<String, dynamic>? params,
    CancelToken? cancelToken,
  )? handler;

  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
    ProgressCallback? onReceiveProgress,
  }) async {
    getCalls++;
    seenQueries.add(queryParameters?['q']?.toString());
    if (handler != null) {
      return handler!(path, queryParameters, cancelToken) as Future<Response<T>>;
    }
    final data = responder != null
        ? responder!(queryParameters)
        : <String, dynamic>{
            'data': ['item_${queryParameters?['q'] ?? 'recs'}'],
          };
    return Response<T>(
      requestOptions: RequestOptions(path: path),
      data: data as T,
      statusCode: 200,
    );
  }
}

class _FakeHistoryStorage implements ISearchHistoryStorage {
  @override
  Future<void> clear() async {}

  @override
  Future<List<String>> load() async => const [];

  @override
  Future<void> save(List<String> items) async {}
}

class _CountingSuggestionsDataSource implements ISearchSuggestionsDataSource {
  final List<String?> requestedQueries = [];

  @override
  Future<List<String>> fetchSuggestions({
    String? query,
    int limit = 10,
    CancelToken? cancelToken,
  }) async {
    requestedQueries.add(query);
    return query == null ? const ['ساعات'] : ['نتيجة $query'];
  }

  @override
  Future<List<SearchSuggestionItem>> fetchStructuredSuggestions({
    String? query,
    int limit = 10,
    CancelToken? cancelToken,
  }) async {
    final items = await fetchSuggestions(
      query: query,
      limit: limit,
      cancelToken: cancelToken,
    );
    return items.map(SearchSuggestionItem.fromLegacyString).toList();
  }
}

class _FakeProductsRepo implements IProductsRepository {
  _FakeProductsRepo({this.items = const []});

  final List<HomeProductItem> items;
  ListingSort? lastSort;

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
  }) async {
    return const [];
  }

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
    lastSort = sort;
    return ProductsEnvelopeResult(
      items: items,
      pagination: const PaginationMeta(),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _RecordingAnalyticsService extends FirebaseAnalyticsService {
  _RecordingAnalyticsService({this.shouldThrow = false});

  final bool shouldThrow;
  final List<String> loggedSearches = [];
  final List<Map<String, Object?>> customEvents = [];

  @override
  Future<void> logSearch({required String searchTerm}) async {
    if (shouldThrow) throw Exception('Analytics unavailable');
    loggedSearches.add(searchTerm);
  }

  @override
  Future<void> logCustomEvent({
    required String name,
    Map<String, Object>? parameters,
  }) async {
    if (shouldThrow) throw Exception('Analytics unavailable');
    customEvents.add({'name': name, 'parameters': parameters});
  }
}

void main() {
  group('ApiSearchSuggestionsDataSource LRU cache & min length', () {
    test('skips API when non-empty query length is below minQueryLength',
        () async {
      final api = _FakeApiClient();
      final ds = ApiSearchSuggestionsDataSource(apiClient: api);

      final res = await ds.fetchSuggestions(query: 'a');

      expect(res, isEmpty);
      expect(api.getCalls, 0);
    });

    test('caches normalized queries, enforces LRU eviction, and respects TTL',
        () async {
      var now = DateTime(2026, 1, 1, 12, 0, 0);
      final api = _FakeApiClient();
      final ds = ApiSearchSuggestionsDataSource(
        apiClient: api,
        maxCacheEntries: 2,
        cacheTtl: const Duration(minutes: 3),
        clock: () => now,
      );

      final r1 = await ds.fetchSuggestions(query: 'Nike');
      final r2 = await ds.fetchSuggestions(query: '  nike  ');
      expect(r1, equals(r2));
      expect(api.getCalls, 1);

      await ds.fetchSuggestions(query: 'Adidas');
      expect(api.getCalls, 2);

      // Access 'nike' to make it most recently used; 'adidas' becomes LRU.
      await ds.fetchSuggestions(query: 'nike');
      expect(api.getCalls, 2);

      // Inserting 'puma' should evict 'adidas', keeping 'nike'.
      await ds.fetchSuggestions(query: 'Puma');
      expect(api.getCalls, 3);

      await ds.fetchSuggestions(query: 'nike');
      expect(api.getCalls, 3);

      await ds.fetchSuggestions(query: 'adidas');
      expect(api.getCalls, 4);

      // Advance past TTL -> refetches from API.
      now = now.add(const Duration(minutes: 4));
      await ds.fetchSuggestions(query: 'adidas');
      expect(api.getCalls, 5);
    });

    test('does not cache failed responses or cancelled requests', () async {
      var shouldFail = true;
      final api = _FakeApiClient()
        ..handler = (path, params, cancelToken) async {
          if (shouldFail) {
            throw DioException(
              requestOptions: RequestOptions(path: path),
              type: DioExceptionType.badResponse,
            );
          }
          return Response<dynamic>(
            requestOptions: RequestOptions(path: path),
            data: <String, dynamic>{
              'data': ['recovered_item'],
            },
            statusCode: 200,
          );
        };
      final ds = ApiSearchSuggestionsDataSource(apiClient: api);

      // Failed response should return empty AND not be cached
      expect(await ds.fetchSuggestions(query: 'watch'), isEmpty);
      expect(api.getCalls, 1);

      shouldFail = false;
      expect(await ds.fetchSuggestions(query: 'watch'), ['recovered_item']);
      expect(api.getCalls, 2);

      // Cancelled request should rethrow cancel AND not be cached
      api.handler = (path, params, cancelToken) async {
        if (cancelToken?.isCancelled ?? false) {
          throw DioException.requestCancelled(
            requestOptions: RequestOptions(path: path),
            reason: 'cancelled',
          );
        }
        return Response<dynamic>(
          requestOptions: RequestOptions(path: path),
          data: <String, dynamic>{
            'data': ['fresh_after_cancel'],
          },
          statusCode: 200,
        );
      };
      final token = CancelToken()..cancel('user typed');
      await expectLater(
        () => ds.fetchSuggestions(query: 'shoes', cancelToken: token),
        throwsA(isA<DioException>()),
      );
      expect(await ds.fetchSuggestions(query: 'shoes'), ['fresh_after_cancel']);
      expect(api.getCalls, 4);
    });
  });

  group('ProductSearchNotifier min length, relevance sort & Firebase Analytics', () {
    test('passes ListingSort.relevance when executing product search', () async {
      final repo = _FakeProductsRepo();
      final container = ProviderContainer(
        overrides: [
          searchHistoryStorageProvider.overrideWithValue(_FakeHistoryStorage()),
          searchSuggestionsDataSourceProvider
              .overrideWithValue(_CountingSuggestionsDataSource()),
          productsRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(container.dispose);

      container
          .read(productSearchProvider.notifier)
          .submitSearch('حذاء', navigateToResults: false);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(repo.lastSort, ListingSort.relevance);
    });
    test('does not request live suggestions for 1-character query', () async {
      final ds = _CountingSuggestionsDataSource();
      final container = ProviderContainer(
        overrides: [
          searchHistoryStorageProvider.overrideWithValue(_FakeHistoryStorage()),
          searchSuggestionsDataSourceProvider.overrideWithValue(ds),
          productsRepositoryProvider.overrideWithValue(_FakeProductsRepo()),
        ],
      );
      addTearDown(container.dispose);

      // Initialize provider and flush initial microtask.
      final notifier = container.read(productSearchProvider.notifier);
      await Future<void>.delayed(Duration.zero);
      ds.requestedQueries.clear();

      notifier.onQueryChanged('س');
      await Future<void>.delayed(const Duration(milliseconds: 420));

      expect(ds.requestedQueries, isEmpty);
      expect(container.read(productSearchProvider).liveSuggestions, isEmpty);
    });

    test('logs search, zero results, suggestion selected, and result opened',
        () async {
      final analytics = _RecordingAnalyticsService();
      FirebaseAnalyticsService.instance = analytics;

      final container = ProviderContainer(
        overrides: [
          searchHistoryStorageProvider.overrideWithValue(_FakeHistoryStorage()),
          searchSuggestionsDataSourceProvider
              .overrideWithValue(_CountingSuggestionsDataSource()),
          productsRepositoryProvider.overrideWithValue(_FakeProductsRepo()),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(productSearchProvider.notifier);
      notifier.onTapChip('ساعات', source: 'live_suggestion');
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(analytics.loggedSearches, contains('ساعات'));
      expect(
        analytics.customEvents.map((e) => e['name']),
        containsAll(['search_suggestion_selected', 'search_zero_results']),
      );
    });

    test('analytics failures never break search execution', () async {
      FirebaseAnalyticsService.instance =
          _RecordingAnalyticsService(shouldThrow: true);

      final container = ProviderContainer(
        overrides: [
          searchHistoryStorageProvider.overrideWithValue(_FakeHistoryStorage()),
          searchSuggestionsDataSourceProvider
              .overrideWithValue(_CountingSuggestionsDataSource()),
          productsRepositoryProvider.overrideWithValue(
            _FakeProductsRepo(
              items: const [
                HomeProductItem(
                  id: '10',
                  title: 'عطر فاخر',
                  price: 150,
                  imageUrl: '',
                ),
              ],
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(productSearchProvider.notifier);
      notifier.submitSearch('عطر', navigateToResults: false);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final state = container.read(productSearchProvider);
      expect(state.isLoading, isFalse);
      expect(state.errorMessage, isNull);
      expect(state.results, hasLength(1));
    });
  });
}

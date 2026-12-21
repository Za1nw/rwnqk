import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/core/di/core_providers.dart';
import 'package:rwnaqk_frontend/core/network/api_client.dart';
import 'package:rwnaqk_frontend/core/routing/app_nav.dart';
import 'package:rwnaqk_frontend/core/services/firebase/firebase_analytics_service.dart';
import 'package:rwnaqk_frontend/modules/catalog/controllers/products_listing_service.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/filter_facets_model.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/repositories/products_repository.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_product_item.dart';
import 'package:rwnaqk_frontend/modules/search/controllers/search_history_storage.dart';
import 'package:rwnaqk_frontend/modules/search/controllers/search_suggestions_service.dart';
import 'package:rwnaqk_frontend/modules/search/models/search_suggestion_item.dart';
import 'package:rwnaqk_frontend/modules/search/providers/search_providers.dart';
import 'package:rwnaqk_frontend/modules/search/views/search_view.dart';
import 'package:rwnaqk_frontend/routes/app_routes.dart';

class _FakeApiClient extends Fake implements ApiClient {
  int getCalls = 0;
  final List<Map<String, dynamic>?> capturedParams = [];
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
    capturedParams.add(queryParameters);
    if (handler != null) {
      return handler!(path, queryParameters, cancelToken) as Future<Response<T>>;
    }
    final isStructured = queryParameters?['format'] == 'structured';
    return Response<T>(
      requestOptions: RequestOptions(path: path),
      data: <String, dynamic>{
        'data': isStructured
            ? [
                {
                  'type': 'product',
                  'id': 1,
                  'name': 'حذاء رياضي',
                  'slug': 'sport-shoe',
                },
                {
                  'type': 'brand',
                  'id': 2,
                  'name': 'Nike',
                  'slug': 'nike',
                },
              ]
            : ['حذاء رياضي', 'Nike'],
      } as T,
      statusCode: 200,
    );
  }
}

class _InMemoryHistory implements ISearchHistoryStorage {
  final List<String> items = [];

  @override
  Future<void> clear() async => items.clear();

  @override
  Future<List<String>> load() async => List<String>.from(items);

  @override
  Future<void> save(List<String> newItems) async {
    items
      ..clear()
      ..addAll(newItems);
  }
}

class _FakeProductsRepo implements IProductsRepository {
  String? lastSearch;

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
    lastSearch = search;
    return const ProductsEnvelopeResult(
      items: [],
      pagination: PaginationMeta(),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _CompleterSuggestionsDataSource implements ISearchSuggestionsDataSource {
  final Map<String, Completer<List<SearchSuggestionItem>>> completers = {};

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
  }) {
    final c = Completer<List<SearchSuggestionItem>>();
    completers[query ?? ''] = c;
    return c.future;
  }
}

class _StaticMixedSuggestions implements ISearchSuggestionsDataSource {
  @override
  Future<List<String>> fetchSuggestions({
    String? query,
    int limit = 10,
    CancelToken? cancelToken,
  }) async =>
      const ['عطور', 'Adidas'];

  @override
  Future<List<SearchSuggestionItem>> fetchStructuredSuggestions({
    String? query,
    int limit = 10,
    CancelToken? cancelToken,
  }) async {
    if (query == null || query.isEmpty) {
      return const [
        SearchSuggestionItem(
          type: SearchSuggestionType.category,
          id: 5,
          name: 'عطور',
        ),
      ];
    }
    return const [
      SearchSuggestionItem(
        type: SearchSuggestionType.product,
        id: 10,
        name: 'حذاء رياضي',
        slug: 'sport-shoe',
      ),
      SearchSuggestionItem(
        type: SearchSuggestionType.category,
        id: 20,
        name: 'أحذية رجالية',
        slug: 'mens-shoes',
      ),
      SearchSuggestionItem(
        type: SearchSuggestionType.brand,
        id: 30,
        name: 'Nike',
        slug: 'nike',
      ),
      SearchSuggestionItem(
        type: SearchSuggestionType.tag,
        id: 40,
        name: 'رياضية',
      ),
    ];
  }
}

class _RecordingAnalytics extends FirebaseAnalyticsService {
  final List<Map<String, Object?>> events = [];

  @override
  Future<void> logSearch({required String searchTerm}) async {}

  @override
  Future<void> logCustomEvent({
    required String name,
    Map<String, Object>? parameters,
  }) async {
    events.add({'name': name, 'parameters': parameters});
  }
}

void main() {
  group('SearchSuggestionItem parsing', () {
    test('parses all four types, optional fields, unknown type, and legacy String', () {
      final prod = SearchSuggestionItem.tryParse({
        'type': 'product',
        'id': 12,
        'name': 'حذاء رياضي',
        'slug': 'sport-shoe',
        'image_url': 'https://example.com/shoe.jpg',
      });
      expect(prod?.type, SearchSuggestionType.product);
      expect(prod?.id, 12);
      expect(prod?.slug, 'sport-shoe');
      expect(prod?.imageUrl, 'https://example.com/shoe.jpg');
      expect(prod?.dedupeKey, 'product:12');

      final cat = SearchSuggestionItem.tryParse({
        'type': 'category',
        'id': 7,
        'name': 'أحذية',
        'slug': 'shoes',
      });
      expect(cat?.type, SearchSuggestionType.category);
      expect(cat?.imageUrl, isNull);

      final brand = SearchSuggestionItem.tryParse({
        'type': 'brand',
        'id': 3,
        'name': 'Nike',
      });
      expect(brand?.type, SearchSuggestionType.brand);
      expect(brand?.slug, isNull);

      final tag = SearchSuggestionItem.tryParse({
        'type': 'tag',
        'id': 9,
        'name': 'رياضية',
      });
      expect(tag?.type, SearchSuggestionType.tag);
      expect(tag?.slug, isNull);

      final unknown = SearchSuggestionItem.tryParse({
        'type': 'future_type',
        'id': 99,
        'name': 'عنصر جديد',
      });
      expect(unknown?.type, SearchSuggestionType.query);
      expect(unknown?.isStructured, isFalse);

      final legacy = SearchSuggestionItem.tryParse('  ساعات  ');
      expect(legacy?.type, SearchSuggestionType.query);
      expect(legacy?.name, 'ساعات');

      expect(SearchSuggestionItem.tryParse({'type': 'product', 'name': ''}), isNull);
      expect(SearchSuggestionItem.tryParse(null), isNull);
    });
  });

  group('ApiSearchSuggestionsDataSource structured LRU cache', () {
    test('isolates legacy and structured caches with Arabic normalization', () async {
      final api = _FakeApiClient();
      final ds = ApiSearchSuggestionsDataSource(apiClient: api);

      final legacy = await ds.fetchSuggestions(query: 'أحذية', limit: 8);
      final structured =
          await ds.fetchStructuredSuggestions(query: 'احذيه', limit: 8);

      expect(legacy, isA<List<String>>());
      expect(structured, isA<List<SearchSuggestionItem>>());
      expect(api.getCalls, 2);
      expect(api.capturedParams.last?['format'], 'structured');

      // Repeat structured with diacritics -> cache hit!
      await ds.fetchStructuredSuggestions(query: 'أَحْذِيَة', limit: 8);
      expect(api.getCalls, 2);
    });
  });

  group('Stale response sequence guard', () {
    test('ignores older slower structured suggestion response', () async {
      final ds = _CompleterSuggestionsDataSource();
      final container = ProviderContainer(
        overrides: [
          searchHistoryStorageProvider.overrideWithValue(_InMemoryHistory()),
          searchSuggestionsDataSourceProvider.overrideWithValue(ds),
          productsRepositoryProvider.overrideWithValue(_FakeProductsRepo()),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(productSearchProvider.notifier);
      notifier.onQueryChanged('حذاء');
      await Future<void>.delayed(const Duration(milliseconds: 380));

      notifier.onQueryChanged('ساعة');
      await Future<void>.delayed(const Duration(milliseconds: 380));

      // Newer response arrives first
      ds.completers['ساعة']!.complete(const [
        SearchSuggestionItem(
          type: SearchSuggestionType.product,
          id: 2,
          name: 'ساعة فاخرة',
        ),
      ]);
      await Future<void>.delayed(Duration.zero);

      // Older response arrives late -> must be ignored
      ds.completers['حذاء']!.complete(const [
        SearchSuggestionItem(
          type: SearchSuggestionType.product,
          id: 1,
          name: 'حذاء قديم',
        ),
      ]);
      await Future<void>.delayed(Duration.zero);

      final names = container
          .read(productSearchProvider)
          .structuredSuggestions
          .map((e) => e.name)
          .toList();
      expect(names, ['ساعة فاخرة']);
    });
  });

  group('RTL UI badges & navigation for all four suggestion types', () {
    testWidgets('renders all four mixed suggestion badges in RTL and keeps recommendations intact',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 780));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            searchHistoryStorageProvider.overrideWithValue(_InMemoryHistory()),
            searchSuggestionsDataSourceProvider
                .overrideWithValue(_StaticMixedSuggestions()),
            productsRepositoryProvider.overrideWithValue(_FakeProductsRepo()),
          ],
          child: const MaterialApp(
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: SearchScreen(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Recommendations remain visible when query is empty
      expect(find.text('عطور'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'حذاء');
      await tester.pump(const Duration(milliseconds: 420));
      await tester.pumpAndSettle();

      expect(find.text('منتج'), findsOneWidget);
      expect(find.text('فئة'), findsOneWidget);
      expect(find.text('ماركة'), findsOneWidget);
      expect(find.text('وسم'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.binding.setSurfaceSize(null);
    });

    testWidgets('navigates correctly for product, category, brand, and tag with analytics',
        (tester) async {
      final analytics = _RecordingAnalytics();
      FirebaseAnalyticsService.instance = analytics;
      final repo = _FakeProductsRepo();
      final pushed = <Map<String, dynamic>>[];

      final container = ProviderContainer(
        overrides: [
          searchHistoryStorageProvider.overrideWithValue(_InMemoryHistory()),
          searchSuggestionsDataSourceProvider
              .overrideWithValue(_StaticMixedSuggestions()),
          productsRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            navigatorKey: AppNav.navigatorKey,
            onGenerateRoute: (settings) {
              if (settings.name != '/') {
                pushed.add({
                  'name': settings.name,
                  'args': settings.arguments,
                });
              }
              return MaterialPageRoute<void>(
                settings: settings,
                builder: (_) => const Scaffold(body: SizedBox.shrink()),
              );
            },
          ),
        ),
      );

      final notifier = container.read(productSearchProvider.notifier);

      notifier.onSelectSuggestionItem(const SearchSuggestionItem(
        type: SearchSuggestionType.product,
        id: 10,
        name: 'حذاء رياضي',
      ));
      await tester.pump();
      expect(pushed.last['name'], AppRoutes.product);
      expect((pushed.last['args'] as Map)['id'], '10');

      notifier.onSelectSuggestionItem(const SearchSuggestionItem(
        type: SearchSuggestionType.category,
        id: 20,
        name: 'أحذية رجالية',
      ));
      await tester.pump();
      expect(pushed.last['name'], AppRoutes.listing);
      expect((pushed.last['args'] as Map)['categoryId'], '20');

      notifier.onSelectSuggestionItem(const SearchSuggestionItem(
        type: SearchSuggestionType.brand,
        id: 30,
        name: 'Nike',
      ));
      await tester.pump();
      expect(pushed.last['name'], AppRoutes.listing);
      expect((pushed.last['args'] as Map)['brandId'], 30);

      notifier.onSelectSuggestionItem(const SearchSuggestionItem(
        type: SearchSuggestionType.tag,
        id: 40,
        name: 'رياضية',
      ));
      await tester.pump();
      expect(repo.lastSearch, 'رياضية');

      final loggedTypes = analytics.events
          .where((e) => e['name'] == 'search_suggestion_selected')
          .map((e) => (e['parameters'] as Map)['type'])
          .toList();
      expect(loggedTypes, ['product', 'category', 'brand', 'tag']);
    });
  });
}

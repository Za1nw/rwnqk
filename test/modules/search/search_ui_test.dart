import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/di/core_providers.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/widgets/common/app_query_chip.dart';
import 'package:rwnaqk_frontend/modules/catalog/controllers/products_listing_service.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/filter_facets_model.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/repositories/products_repository.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_product_item.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/shop_top_bar.dart';
import 'package:rwnaqk_frontend/modules/search/controllers/search_history_storage.dart';
import 'package:rwnaqk_frontend/modules/search/controllers/search_suggestions_service.dart';
import 'package:rwnaqk_frontend/modules/search/models/search_suggestion_item.dart';
import 'package:rwnaqk_frontend/modules/search/providers/search_providers.dart';
import 'package:rwnaqk_frontend/modules/search/views/search_results_view.dart';
import 'package:rwnaqk_frontend/modules/search/views/search_view.dart';
import 'package:rwnaqk_frontend/modules/search/widgets/search_chip_group.dart';
import 'package:rwnaqk_frontend/routes/app_routes.dart';

class _InMemoryHistoryStorage implements ISearchHistoryStorage {
  _InMemoryHistoryStorage([List<String>? initial])
      : items = List<String>.from(initial ?? const []);

  List<String> items;

  @override
  Future<List<String>> load() async => List<String>.from(items);

  @override
  Future<void> save(List<String> newItems) async {
    items = List<String>.from(newItems);
  }

  @override
  Future<void> clear() async {
    items = [];
  }
}

class _FakeSuggestionsDataSource implements ISearchSuggestionsDataSource {
  @override
  Future<List<String>> fetchSuggestions({
    String? query,
    int limit = 10,
    CancelToken? cancelToken,
  }) async {
    if (query == null || query.trim().isEmpty) {
      return const ['ساعات', 'عطور', 'Adidas'];
    }
    return ['ساعة كلاسيك', 'ساعات ذكية']
        .where((e) => e.contains(query.trim()))
        .toList();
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
    final q = (search ?? '').trim();
    return ProductsEnvelopeResult(
      items: q.isEmpty
          ? const []
          : const [
              HomeProductItem(
                id: '101',
                title: 'ساعة كلاسيك ستيل',
                price: 20000,
                imageUrl: '',
              ),
            ],
      pagination: const PaginationMeta(),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  Widget wrap({
    required Widget child,
    required _InMemoryHistoryStorage historyStorage,
    Brightness brightness = Brightness.light,
  }) {
    final theme = ThemeData(
      brightness: brightness,
      useMaterial3: true,
      inputDecorationTheme: const InputDecorationTheme(
        filled: true,
        fillColor: LightColors.card,
        border: OutlineInputBorder(),
        enabledBorder: OutlineInputBorder(),
        focusedBorder: OutlineInputBorder(),
      ),
    );
    return ProviderScope(
      overrides: [
        searchHistoryStorageProvider.overrideWithValue(historyStorage),
        searchSuggestionsDataSourceProvider
            .overrideWithValue(_FakeSuggestionsDataSource()),
        productsRepositoryProvider.overrideWithValue(_FakeProductsRepo()),
      ],
      child: MaterialApp(
        theme: theme,
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: child,
        ),
      ),
    );
  }

  testWidgets(
      'SearchScreen hides history section completely when empty and shows dynamic recommendations',
      (tester) async {
    final storage = _InMemoryHistoryStorage();
    await tester.binding.setSurfaceSize(const Size(360, 780));

    await tester.pumpWidget(
      wrap(
        historyStorage: storage,
        child: const SearchScreen(),
      ),
    );
    await tester.pumpAndSettle();

    // History section is completely hidden when empty
    expect(find.text(Tk.searchHistory), findsNothing);
    expect(find.byIcon(Icons.history_rounded), findsNothing);

    // Dynamic recommendations from backend are shown
    expect(find.text('ساعات'), findsOneWidget);
    expect(find.text('عطور'), findsOneWidget);
    expect(find.text('Adidas'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.binding.setSurfaceSize(null);
  });

  testWidgets(
      'SearchScreen loads saved history from device, removes item, and renders cleanly at 360px Light & Dark',
      (tester) async {
    for (final brightness in [Brightness.light, Brightness.dark]) {
      final storage = _InMemoryHistoryStorage(['بنطال جينز', 'ساعة كلاسيك']);
      await tester.binding.setSurfaceSize(const Size(360, 780));
      await tester.pumpWidget(
        wrap(
          brightness: brightness,
          historyStorage: storage,
          child: const SearchScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.photo_camera_outlined), findsNothing);
      expect(find.text('بنطال جينز'), findsOneWidget);
      expect(find.text('ساعة كلاسيك'), findsOneWidget);
      expect(find.text('ساعات'), findsOneWidget);

      final textField = tester.widget<TextField>(find.byType(TextField));
      expect(textField.decoration?.filled, isFalse);
      expect(textField.decoration?.enabledBorder, InputBorder.none);
      expect(textField.decoration?.focusedBorder, InputBorder.none);
      expect(tester.takeException(), isNull);
    }
    await tester.binding.setSurfaceSize(null);
  });

  testWidgets('SearchScreen saves submitted query to device storage and shows live backend suggestions',
      (tester) async {
    final storage = _InMemoryHistoryStorage(['حذاء رياضي']);
    await tester.pumpWidget(
      wrap(
        historyStorage: storage,
        child: const SearchScreen(),
      ),
    );
    await tester.pumpAndSettle();

    // Remove saved history item -> persisted & section hidden
    await tester.tap(find.byIcon(Icons.close_rounded).first);
    await tester.pumpAndSettle();
    expect(storage.items, isEmpty);
    expect(find.byIcon(Icons.history_rounded), findsNothing);

    // Type to trigger lightweight suggestions ONLY (no full product search yet)
    await tester.enterText(find.byType(TextField), 'ساعة');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    expect(find.text('البحث عن "ساعة"'), findsOneWidget);
    expect(find.text('ساعة كلاسيك'), findsOneWidget);
    expect(find.text('ساعة كلاسيك ستيل'), findsNothing);

    // Submit search -> persisted in device storage
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(storage.items, contains('ساعة'));
  });

  testWidgets(
      'ShopTopBar shows clear and submit buttons when non-empty and never shows camera',
      (tester) async {
    final controller = TextEditingController(text: 'ساعة');
    var cleared = false;
    String? submitted;

    await tester.pumpWidget(
      wrap(
        historyStorage: _InMemoryHistoryStorage(),
        child: Scaffold(
          backgroundColor: LightColors.background,
          body: ShopTopBar(
            title: 'بحث',
            searchHint: 'بحث',
            controller: controller,
            onChanged: (v) {
              if (v.isEmpty) cleared = true;
            },
            onSubmitted: (v) => submitted = v,
            onBack: () {},
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.byIcon(Icons.photo_camera_outlined), findsNothing);
    expect(find.byIcon(Icons.close_rounded), findsOneWidget);
    expect(find.byIcon(Icons.arrow_forward_rounded), findsOneWidget);
    expect(find.byIcon(Icons.arrow_back_ios_new_rounded), findsOneWidget);

    await tester.tap(find.byIcon(Icons.arrow_forward_rounded));
    await tester.pump();
    expect(submitted, 'ساعة');

    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pump();

    expect(controller.text, isEmpty);
    expect(cleared, isTrue);
    controller.dispose();
  });

  testWidgets('AppQueryChip and SearchChipGroup render and respond to taps',
      (tester) async {
    String? tapped;
    var removed = false;

    await tester.pumpWidget(
      wrap(
        historyStorage: _InMemoryHistoryStorage(),
        child: Scaffold(
          body: Column(
            children: [
              AppQueryChip(
                text: 'عطور',
                onRemove: () => removed = true,
              ),
              SearchChipGroup(
                items: const ['ساعة', 'جينز'],
                variant: SearchChipVariant.recommendation,
                onTap: (v) => tapped = v,
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('ساعة'));
    expect(tapped, 'ساعة');

    await tester.tap(find.byIcon(Icons.close_rounded));
    expect(removed, isTrue);
  });

  testWidgets(
      'SearchResultsScreen renders cleanly at 360px Light & Dark and submit does not stack duplicate route',
      (tester) async {
    var pushedRoutes = 0;

    for (final brightness in [Brightness.light, Brightness.dark]) {
      final storage = _InMemoryHistoryStorage();
      await tester.binding.setSurfaceSize(const Size(360, 780));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            searchHistoryStorageProvider.overrideWithValue(storage),
            searchSuggestionsDataSourceProvider
                .overrideWithValue(_FakeSuggestionsDataSource()),
            productsRepositoryProvider.overrideWithValue(_FakeProductsRepo()),
          ],
          child: MaterialApp(
            theme: ThemeData(brightness: brightness, useMaterial3: true),
            onGenerateRoute: (settings) {
              if (settings.name == AppRoutes.searchResults) {
                pushedRoutes++;
                return MaterialPageRoute<void>(
                  settings: settings,
                  builder: (_) => const Directionality(
                    textDirection: TextDirection.rtl,
                    child: SearchResultsScreen(),
                  ),
                );
              }
              return MaterialPageRoute<void>(
                builder: (_) => const Directionality(
                  textDirection: TextDirection.rtl,
                  child: SearchResultsScreen(),
                ),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'ساعة');
      await tester.pump();
      await tester.tap(find.byIcon(Icons.arrow_forward_rounded));
      await tester.pumpAndSettle();

      expect(pushedRoutes, 0);
      expect(find.text('نتائج "ساعة"'), findsOneWidget);
      expect(find.text('ساعة كلاسيك ستيل'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
    await tester.binding.setSurfaceSize(null);
  });

  testWidgets('Popping SearchScreen clears query so re-entering opens empty',
      (tester) async {
    final storage = _InMemoryHistoryStorage();
    await tester.pumpWidget(
      wrap(
        historyStorage: storage,
        child: Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const SearchScreen(),
                  ),
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Open SearchScreen and type query
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'ساعة');
    await tester.pump();
    expect(find.text('ساعة'), findsOneWidget);

    // Pop back to Home
    await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
    await tester.pumpAndSettle();

    // Re-open SearchScreen -> input is empty
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    final tf = tester.widget<TextField>(find.byType(TextField));
    expect(tf.controller?.text, isEmpty);
  });
}

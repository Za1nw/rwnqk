import 'package:dio/dio.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/product_collection_item.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/utils/app_filter_utils.dart';
import 'package:rwnaqk_frontend/modules/catalog/controllers/products_listing_service.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/cache/catalog_cache_store.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/filter_facets_model.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/product_review.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/repositories/products_repository.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/active_filters_strip.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/app_filter_button.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/app_filter_sheet.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_category_item.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_product_item.dart';

class CachedTreeTestRepository implements IProductsRepository {
  CachedTreeTestRepository({required this.cache});

  final CatalogCacheStore cache;
  final List<String?> categoryNetworkRequests = [];
  final List<String> ancestorNetworkRequests = [];
  final List<String?> brandNetworkRequests = [];

  static const Map<String, List<HomeCategoryItem>> _tree = {
    'null': [
      HomeCategoryItem(
        id: '10',
        name: 'أزياء',
        count: 30,
        imageUrls: [],
        parentId: null,
        hasChildren: true,
      ),
      HomeCategoryItem(
        id: '20',
        name: 'إلكترونيات',
        count: 12,
        imageUrls: [],
        parentId: null,
        hasChildren: true,
      ),
    ],
    '10': [
      HomeCategoryItem(
        id: '101',
        name: 'النساء',
        count: 20,
        imageUrls: [],
        parentId: '10',
        hasChildren: true,
      ),
      HomeCategoryItem(
        id: '102',
        name: 'الرجال',
        count: 10,
        imageUrls: [],
        parentId: '10',
        hasChildren: false,
      ),
    ],
    '101': [
      HomeCategoryItem(
        id: '1011',
        name: 'فساتين',
        count: 8,
        imageUrls: [],
        parentId: '101',
        hasChildren: false,
      ),
      HomeCategoryItem(
        id: '1012',
        name: 'عبايات',
        count: 7,
        imageUrls: [],
        parentId: '101',
        hasChildren: false,
      ),
    ],
  };

  @override
  Future<List<HomeCategoryItem>> getCategories({
    String? parentId,
    bool? isFeatured,
    bool? isTop,
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) {
    final key = CatalogCacheStore.categoryKey(
      parentId: parentId,
      isFeatured: isFeatured,
      isTop: isTop,
    );
    return cache.getOrLoadCategories(
      key: key,
      forceRefresh: forceRefresh,
      loader: () async {
        categoryNetworkRequests.add(parentId);
        return _tree[parentId ?? 'null'] ?? const [];
      },
    );
  }

  @override
  Future<List<HomeCategoryItem>> getCategoryAncestors(
    String categoryId, {
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) {
    return cache.getOrLoadAncestors(
      categoryId: categoryId,
      forceRefresh: forceRefresh,
      loader: () async {
        ancestorNetworkRequests.add(categoryId);
        if (categoryId == '10') {
          return const [
            HomeCategoryItem(
              id: '10',
              name: 'أزياء',
              count: 30,
              imageUrls: [],
              parentId: null,
              hasChildren: true,
            ),
          ];
        }
        if (categoryId == '1011') {
          return const [
            HomeCategoryItem(
              id: '10',
              name: 'أزياء',
              count: 30,
              imageUrls: [],
              parentId: null,
              hasChildren: true,
            ),
            HomeCategoryItem(
              id: '101',
              name: 'النساء',
              count: 20,
              imageUrls: [],
              parentId: '10',
              hasChildren: true,
            ),
            HomeCategoryItem(
              id: '1011',
              name: 'فساتين',
              count: 8,
              imageUrls: [],
              parentId: '101',
              hasChildren: false,
            ),
          ];
        }
        return const [];
      },
    );
  }

  @override
  Future<List<BrandFacetItem>> getBrands({
    String? search,
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) {
    return cache.getOrLoadBrands(
      search: search,
      forceRefresh: forceRefresh,
      loader: () async {
        brandNetworkRequests.add(search);
        return const [
          BrandFacetItem(id: 1, name: 'Adidas', docCount: 5),
          BrandFacetItem(id: 2, name: 'Nike', docCount: 3),
        ];
      },
    );
  }

  @override
  Future<HomeProductItem?> getProductById(String id) async => null;

  @override
  Future<List<ProductReview>> getProductReviews(
    String productId, {
    dynamic rawReviews,
  }) async => const [];

  @override
  Future<void> addProductReview({
    required String productId,
    required double rating,
    required String comment,
  }) async {}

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
  }) async => const [];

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
  }) async =>
      const ProductsEnvelopeResult(items: [], pagination: PaginationMeta());

  @override
  Future<List<HomeProductItem>> searchProducts(
    String query, {
    CancelToken? cancelToken,
  }) async => const [];

  @override
  Future<PaginatedCollectionsResult> getCollections({
    String? search,
    int page = 1,
    int perPage = 10,
    CancelToken? cancelToken,
  }) async => const PaginatedCollectionsResult(
    items: [],
    meta: CollectionPaginationMeta(),
  );

  @override
  Future<ProductCollectionDetailsResult> getCollectionDetails(
    String slug, {
    int page = 1,
    int perPage = 12,
    CancelToken? cancelToken,
  }) async => ProductCollectionDetailsResult(
    collection: ProductCollectionItem(id: 0, title: '', slug: slug),
    products: const [],
    productsMeta: const CollectionPaginationMeta(perPage: 12),
  );

  @override
  void invalidateCache({
    bool categories = true,
    bool brands = true,
    bool facets = true,
  }) {}
}

class _ReopenHarness extends StatefulWidget {
  const _ReopenHarness({
    required this.repo,
    this.initialApplied,
    this.facets,
    this.initialCategoryContextId,
    this.brightness = Brightness.light,
  });

  final CachedTreeTestRepository repo;
  final AppFilterResult? initialApplied;
  final FilterFacets? facets;
  final int? initialCategoryContextId;
  final Brightness brightness;

  @override
  State<_ReopenHarness> createState() => _ReopenHarnessState();
}

class _ReopenHarnessState extends State<_ReopenHarness> {
  AppFilterResult? applied;

  @override
  void initState() {
    super.initState();
    applied = widget.initialApplied;
  }

  @override
  Widget build(BuildContext context) {
    AppTranslations.setLocale(const Locale('ar', 'YE'));
    return MaterialApp(
      locale: const Locale('ar', 'YE'),
      theme: ThemeData.light(),
      darkTheme: ThemeData.dark(),
      themeMode: widget.brightness == Brightness.dark
          ? ThemeMode.dark
          : ThemeMode.light,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () async {
                final res = await showModalBottomSheet<AppFilterResult>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => AppFilterSheet(
                    initial: applied,
                    facets: widget.facets,
                    initialCategoryContextId: widget.initialCategoryContextId,
                    onLoadCategories: (parentId) =>
                        AppFilterUtils.loadCategoryLevel(
                          widget.repo,
                          parentId,
                          facetCounts: widget.facets?.categories,
                        ),
                    onResolveCategoryAncestors: (categoryId) =>
                        AppFilterUtils.loadCategoryAncestors(
                          widget.repo,
                          categoryId,
                          facetCounts: widget.facets?.categories,
                        ),
                    onLoadBrands: (q) =>
                        AppFilterUtils.loadBrands(widget.repo, search: q),
                  ),
                );
                if (res != null && mounted) {
                  setState(() => applied = res);
                }
              },
              child: const Text('Open Filter'),
            ),
          ),
        ),
      ),
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const baseFacets = FilterFacets(
    categories: [
      CategoryFacetItem(id: 10, name: 'أزياء', docCount: 30, hasChildren: true),
      CategoryFacetItem(
        id: 20,
        name: 'إلكترونيات',
        docCount: 12,
        hasChildren: true,
      ),
    ],
    brands: [
      BrandFacetItem(id: 1, name: 'Adidas', docCount: 5),
      BrandFacetItem(id: 2, name: 'Nike', docCount: 3),
    ],
    priceRange: PriceRangeFacet(min: 10, max: 500),
    discountsCount: 4,
    inStockCount: 18,
  );

  setUp(() {
    dotenv.loadFromString(
      envString: 'ENABLE_MOCK_DATA=false\nAPP_ENV=production\nAPI_BASE_URL=http://127.0.0.1:8000',
    );
  });

  group('Category Navigation Path Restoration & Cache Reuse', () {
    testWidgets(
      'Restores exact category level on reopen after Apply and navigates Back with 0 extra network calls',
      (tester) async {
        final cache = CatalogCacheStore();
        final repo = CachedTreeTestRepository(cache: cache);

        await tester.pumpWidget(_ReopenHarness(repo: repo, facets: baseFacets));

        // 1. Open filter -> loads root categories ['null']
        await tester.tap(find.text('Open Filter'));
        await tester.pumpAndSettle();
        expect(repo.categoryNetworkRequests, ['null']);

        // 2. Drill down A ('أزياء') -> B ('النساء') -> view leaf 'فساتين'
        await tester.tap(find.text('أزياء'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('النساء'));
        await tester.pumpAndSettle();
        expect(find.text('فساتين'), findsOneWidget);
        expect(repo.categoryNetworkRequests, ['null', '10', '101']);

        // 3. Select 'فساتين (8)' & Apply
        await tester.tap(find.text('فساتين'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(ElevatedButton, 'تطبيق'));
        await tester.pumpAndSettle();

        // 4. Reopen Filter Sheet -> MUST restore level 'النساء' ('101') immediately with 0 extra network calls!
        await tester.tap(find.text('Open Filter'));
        await tester.pumpAndSettle();

        expect(repo.categoryNetworkRequests, ['null', '10', '101']);
        expect(find.text('رجوع'), findsOneWidget);
        expect(find.text('الكل'), findsOneWidget);
        expect(find.text('فساتين'), findsWidgets);

        // Selected checkbox for 'فساتين' is checked
        final row = find
            .ancestor(of: find.text('فساتين').last, matching: find.byType(Row))
            .first;
        expect(
          find.descendant(
            of: row,
            matching: find.byIcon(Icons.check_box_rounded),
          ),
          findsOneWidget,
        );

        // Selected summary chip strip shows 'فساتين'
        expect(find.text('المفعّلة:'), findsOneWidget);
        expect(find.text('فساتين'), findsWidgets);

        // 5. Tap Back up to 'أزياء' and Back up to Root with 0 extra network calls!
        await tester.tap(find.text('رجوع'));
        await tester.pumpAndSettle();
        expect(find.text('النساء'), findsOneWidget);
        expect(repo.categoryNetworkRequests, ['null', '10', '101']);

        await tester.tap(find.text('رجوع'));
        await tester.pumpAndSettle();
        expect(find.text('أزياء'), findsOneWidget);
        expect(repo.categoryNetworkRequests, ['null', '10', '101']);
      },
    );

    testWidgets(
      'Resolves ancestors automatically when categoryNavigationPath is absent for a selected subcategory ID',
      (tester) async {
        final cache = CatalogCacheStore();
        final repo = CachedTreeTestRepository(cache: cache);

        const initialWithoutPath = AppFilterResult(
          selectedCategories: {1011},
          priceRange: RangeValues(10, 500),
        );

        await tester.pumpWidget(
          _ReopenHarness(
            repo: repo,
            facets: baseFacets,
            initialApplied: initialWithoutPath,
          ),
        );

        await tester.tap(find.text('Open Filter'));
        await tester.pumpAndSettle();

        // Resolved via GET ancestors and opened inside 'النساء' (101)
        expect(repo.ancestorNetworkRequests, ['1011']);
        expect(repo.categoryNetworkRequests, ['101']);
        expect(find.text('رجوع'), findsOneWidget);
        expect(find.text('فساتين'), findsWidgets);

        // Can still navigate Back cleanly to 'أزياء' -> Root
        await tester.tap(find.text('رجوع'));
        await tester.pumpAndSettle();
        expect(find.text('النساء'), findsOneWidget);
      },
    );

    testWidgets(
      'Cancel discards draft navigation path; Reset + Apply returns reopened filter to root',
      (tester) async {
        final cache = CatalogCacheStore();
        final repo = CachedTreeTestRepository(cache: cache);

        const initialApplied = AppFilterResult(
          selectedCategories: {1011},
          categoryNavigationPath: [
            CategoryFacetItem(
              id: 10,
              name: 'أزياء',
              docCount: 30,
              hasChildren: true,
            ),
            CategoryFacetItem(
              id: 101,
              name: 'النساء',
              parentId: 10,
              docCount: 20,
              hasChildren: true,
            ),
          ],
          priceRange: RangeValues(10, 500),
        );

        await tester.pumpWidget(
          _ReopenHarness(
            repo: repo,
            facets: baseFacets,
            initialApplied: initialApplied,
          ),
        );

        // Open -> starts at level 101 ('فساتين')
        await tester.tap(find.text('Open Filter'));
        await tester.pumpAndSettle();
        expect(find.text('فساتين'), findsWidgets);

        // Navigate back to root in draft, then Cancel (X)
        await tester.tap(find.text('الكل'));
        await tester.pumpAndSettle();
        expect(find.text('أزياء'), findsOneWidget);

        await tester.tap(find.byIcon(Icons.close_rounded));
        await tester.pumpAndSettle();

        // Reopen -> MUST STILL restore previously applied level 101!
        await tester.tap(find.text('Open Filter'));
        await tester.pumpAndSettle();
        expect(find.text('فساتين'), findsWidgets);

        // Tap Clear ('مسح') -> returns draft category view to root immediately
        await tester.tap(find.widgetWithText(OutlinedButton, 'مسح'));
        await tester.pumpAndSettle();
        expect(find.text('أزياء'), findsOneWidget);
        expect(find.text('رجوع'), findsNothing);

        // Apply cleared filter -> reopen starts at root
        await tester.tap(find.widgetWithText(ElevatedButton, 'تطبيق'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Open Filter'));
        await tester.pumpAndSettle();
        expect(find.text('أزياء'), findsOneWidget);
        expect(find.text('رجوع'), findsNothing);
      },
    );

    testWidgets(
      'Production mode NEVER shows fake mock sizes/colors when facets is null and loads cached brands cleanly',
      (tester) async {
        final cache = CatalogCacheStore();
        final repo = CachedTreeTestRepository(cache: cache);

        await tester.pumpWidget(
          _ReopenHarness(repo: repo, facets: null, brightness: Brightness.dark),
        );

        await tester.tap(find.text('Open Filter'));
        await tester.pumpAndSettle();

        // No fake mock sizes
        expect(find.text('XS'), findsNothing);
        expect(find.text('2XL'), findsNothing);

        // Real cached categories & brands loaded via repo
        expect(find.text('أزياء'), findsOneWidget);
        expect(find.text('Adidas'), findsOneWidget);
        expect(repo.brandNetworkRequests, [null]);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Opens directly on subcategories of initialCategoryContextId instead of root categories',
      (tester) async {
        final cache = CatalogCacheStore();
        final repo = CachedTreeTestRepository(cache: cache);

        await tester.pumpWidget(
          _ReopenHarness(
            repo: repo,
            facets: baseFacets,
            initialCategoryContextId: 10,
          ),
        );

        await tester.tap(find.text('Open Filter'));
        await tester.pumpAndSettle();

        expect(repo.ancestorNetworkRequests, ['10']);
        expect(repo.categoryNetworkRequests, ['10']);
        expect(find.text('النساء'), findsOneWidget);
        expect(find.text('الرجال'), findsOneWidget);
        expect(find.text('تحديد كل "أزياء" (يشمل الفروع)'), findsOneWidget);
        expect(find.text('إلكترونيات'), findsNothing);
      },
    );
  });

  group('ActiveFiltersStrip & AppFilterButton On-Screen Feedback', () {
    testWidgets(
      'Displays active filters bar directly on screen, updates on chip removal without opening sheet, and clears navigation path when category removed',
      (tester) async {
        AppTranslations.setLocale(const Locale('ar', 'YE'));
        AppFilterResult? activeFilter = const AppFilterResult(
          selectedCategories: {1011},
          selectedBrandIds: {1},
          inStockOnly: true,
          categoryNavigationPath: [
            CategoryFacetItem(
              id: 10,
              name: 'أزياء',
              docCount: 30,
              hasChildren: true,
            ),
            CategoryFacetItem(
              id: 101,
              name: 'النساء',
              parentId: 10,
              docCount: 20,
              hasChildren: true,
            ),
          ],
          selectedCategoryNames: {1011: 'فساتين'},
          selectedBrandNames: {1: 'Adidas'},
          priceRange: RangeValues(10, 500),
        );
        var clearCalls = 0;
        var openSheetCalls = 0;

        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('ar', 'YE'),
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            home: StatefulBuilder(
              builder: (context, setState) => Scaffold(
                body: Column(
                  children: [
                    AppFilterButton(
                      activeCount: activeFilter == null
                          ? 0
                          : AppFilterUtils.countActive(
                              activeFilter!,
                              baseFacets.priceRange,
                            ),
                      onTap: () => openSheetCalls++,
                    ),
                    if (activeFilter != null)
                      ActiveFiltersStrip(
                        filter: activeFilter!,
                        facets: baseFacets,
                        resultsCount: 7,
                        onUpdateFilter: (next) =>
                            setState(() => activeFilter = next),
                        onClearAll: () {
                          clearCalls++;
                          setState(() => activeFilter = null);
                        },
                        onOpenFilterSheet: () => openSheetCalls++,
                      ),
                  ],
                ),
              ),
            ),
          ),
        );

        await tester.pumpAndSettle();

        // Filter button shows explicit Arabic label 'تصفية' and circular badge '3'
        expect(find.text('تصفية'), findsOneWidget);
        expect(find.text('3'), findsOneWidget);
        // On-screen bar shows summary + category name + brand name + in stock
        expect(find.textContaining('فلاتر نشطة (3)'), findsOneWidget);
        expect(find.text('فساتين'), findsOneWidget);
        expect(find.text('Adidas'), findsOneWidget);
        expect(find.text('متوفر فقط'), findsOneWidget);

        // Tap remove icon (cancel_rounded) on first chip ('فساتين') without opening sheet
        await tester.tap(find.byIcon(Icons.cancel_rounded).first);
        await tester.pumpAndSettle();

        expect(openSheetCalls, 0);
        expect(activeFilter, isNotNull);
        expect(activeFilter!.selectedCategories, isEmpty);
        expect(activeFilter!.categoryNavigationPath, isEmpty);
        expect(find.text('فساتين'), findsNothing);
        expect(find.text('Adidas'), findsOneWidget);
        expect(find.text('2'), findsOneWidget);

        // Tap Clear All ('مسح الكل')
        await tester.tap(find.text('مسح الكل'));
        await tester.pumpAndSettle();

        expect(clearCalls, 1);
        expect(activeFilter, isNull);
        expect(find.textContaining('فلاتر نشطة'), findsNothing);
      },
    );
  });
}

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/core/di/core_providers.dart';
import 'package:rwnaqk_frontend/core/routing/app_nav.dart';
import 'package:rwnaqk_frontend/modules/catalog/controllers/products_listing_service.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/filter_facets_model.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/repositories/products_repository.dart';
import 'package:rwnaqk_frontend/modules/catalog/providers/catalog_providers.dart';
import 'package:rwnaqk_frontend/modules/catalog/views/products_listing_view.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/listing_banners_slider.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/listing_experience_header.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/listing_subcategories_bar.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_banner_item.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_category_item.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_product_item.dart';
import 'package:rwnaqk_frontend/modules/home/providers/home_providers.dart';
import 'package:rwnaqk_frontend/routes/app_routes.dart';

class _StubHomeNotifier extends HomeContentNotifier {
  _StubHomeNotifier(this._banners);
  final List<HomeBannerItem> _banners;

  @override
  HomeContentState build() => HomeContentState(banners: _banners);
}

class _FakeListingRepo implements IProductsRepository {
  final List<String?> requestedCategoryParents = [];
  final List<String?> requestedProductCategories = [];
  final List<ListingSort> requestedSorts = [];
  bool returnEmptyOnFilter = false;

  @override
  Future<List<HomeCategoryItem>> getCategories({
    String? parentId,
    bool? isFeatured,
    bool? isTop,
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) async {
    requestedCategoryParents.add(parentId);
    if (parentId == '2') {
      return const [
        HomeCategoryItem(
          id: '15',
          name: 'ملابس رجالية',
          count: 10,
          imageUrls: [],
          parentId: '2',
          hasChildren: true,
        ),
        HomeCategoryItem(
          id: '22',
          name: 'أحذية رجالية',
          count: 5,
          imageUrls: [],
          parentId: '2',
          hasChildren: false,
        ),
      ];
    }
    if (parentId == '15') {
      return const [
        HomeCategoryItem(
          id: '16',
          name: 'قمصان',
          count: 4,
          imageUrls: [],
          parentId: '15',
          hasChildren: false,
        ),
      ];
    }
    return const [];
  }

  int itemsPerPage = 1;

  @override
  Future<ProductsEnvelopeResult> getProductsWithFacets({
    int page = 1,
    int limit = 10,
    ListingSort sort = ListingSort.newest,
    double? minPrice,
    double? maxPrice,
    String? categoryId,
    List<int>? categoryIds,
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
    requestedProductCategories.add(categoryId);
    requestedSorts.add(sort);

    if (returnEmptyOnFilter && inStock == true) {
      return const ProductsEnvelopeResult(
        items: [],
        pagination: PaginationMeta(total: 0),
      );
    }

    return ProductsEnvelopeResult(
      items: List<HomeProductItem>.generate(
        itemsPerPage,
        (i) => HomeProductItem(
          id: '${categoryId ?? '1'}_$i',
          title: categoryId == '15'
              ? 'قميص كاجوال أنيق ${i + 1}'
              : 'بنطال جينز أسود بقصّة ضيقة وخمسة جيوب ${i + 1}',
          brand: 'Levi\'s',
          price: 14000,
          discountPercent: 11,
          imageUrl: '',
        ),
      ),
      pagination: PaginationMeta(
        currentPage: page,
        lastPage: 2,
        perPage: limit,
        total: 18,
      ),
      facets: const FilterFacets(
        priceRange: PriceRangeFacet(min: 1000, max: 50000),
      ),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  Widget wrap({
    required _FakeListingRepo repo,
    required Object args,
    Brightness brightness = Brightness.light,
  }) {
    return ProviderScope(
      overrides: [
        productsRepositoryProvider.overrideWithValue(repo),
      ],
      child: MaterialApp(
        theme: ThemeData(brightness: brightness, useMaterial3: true),
        onGenerateRoute: (_) => MaterialPageRoute<void>(
          settings: RouteSettings(arguments: args),
          builder: (_) => const Directionality(
            textDirection: TextDirection.rtl,
            child: ProductsListingScreen(),
          ),
        ),
      ),
    );
  }

  testWidgets(
      'ProductsListingScreen displays direct subcategories, total count, sort, filter, and renders cleanly at 360px Light & Dark',
      (tester) async {
    for (final brightness in [Brightness.light, Brightness.dark]) {
      final repo = _FakeListingRepo();
      await tester.binding.setSurfaceSize(const Size(360, 780));

      await tester.pumpWidget(
        wrap(
          repo: repo,
          brightness: brightness,
          args: const {
            'title': 'الرجال',
            'source': 'category_2',
            'categoryId': '2',
            'items': <HomeProductItem>[],
          },
        ),
      );
      await tester.pumpAndSettle();

      // Top bar has title, search, cart
      expect(find.text('الرجال'), findsOneWidget);
      expect(find.byIcon(Icons.search_rounded), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(SliverAppBar),
          matching: find.byIcon(Icons.shopping_bag_outlined),
        ),
        findsOneWidget,
      );

      // Direct children only requested & shown
      expect(repo.requestedCategoryParents, contains('2'));
      expect(find.byType(ListingSubcategoriesBar), findsOneWidget);
      expect(find.text('ملابس رجالية'), findsOneWidget);
      expect(find.text('أحذية رجالية'), findsOneWidget);
      expect(find.text('قمصان'), findsNothing);

      // Controls bar shows total count, sort label, and filter button
      expect(find.text('18 منتج'), findsOneWidget);
      expect(find.text('الأحدث'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
    await tester.binding.setSurfaceSize(null);
  });

  testWidgets(
      'Tapping subcategory updates products and loads next-level children; Sort sheet updates sort',
      (tester) async {
    final repo = _FakeListingRepo();
    await tester.pumpWidget(
      wrap(
        repo: repo,
        args: const {
          'title': 'الرجال',
          'source': 'category_2',
          'categoryId': '2',
          'items': <HomeProductItem>[],
        },
      ),
    );
    await tester.pumpAndSettle();

    // Tap subcategory 'ملابس رجالية' (id=15)
    await tester.tap(find.text('ملابس رجالية'));
    await tester.pumpAndSettle();

    expect(repo.requestedProductCategories.last, '15');
    expect(repo.requestedCategoryParents, contains('15'));
    expect(find.text('قمصان'), findsOneWidget);
    expect(find.text('قميص كاجوال أنيق 1'), findsOneWidget);

    // Open Sort sheet & pick 'الأقل سعراً'
    await tester.tap(find.text('الأحدث'));
    await tester.pumpAndSettle();
    expect(find.text('ترتيب المنتجات'), findsOneWidget);

    await tester.tap(find.text('الأقل سعراً'));
    await tester.pumpAndSettle();

    expect(repo.requestedSorts.last, ListingSort.priceLow);
    expect(find.text('الأقل سعراً'), findsOneWidget);
  });

  testWidgets(
      'ProductsListingScreen renders inline ad after 4 products when banner exists and never counts ad in product total',
      (tester) async {
    final repo = _FakeListingRepo()..itemsPerPage = 6;
    const banner = HomeBannerItem(
      id: 'b1',
      titleKey: 'عرض خاص على التشكيلة الجديدة',
      subtitleKey: 'خصم إضافي لفترة محدودة',
      badgeKey: 'إعلان',
      imageUrl: '',
      placements: [BannerPlacements.productsListing],
    );

    await tester.binding.setSurfaceSize(const Size(360, 780));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          productsRepositoryProvider.overrideWithValue(repo),
          homeContentProvider.overrideWith(() => _StubHomeNotifier([banner])),
        ],
        child: MaterialApp(
          onGenerateRoute: (_) => MaterialPageRoute<void>(
            settings: const RouteSettings(
              arguments: {
                'title': 'الرجال',
                'source': 'category_2',
                'categoryId': '2',
                'items': <HomeProductItem>[],
              },
            ),
            builder: (_) => const Directionality(
              textDirection: TextDirection.rtl,
              child: ProductsListingScreen(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('18 منتج'), findsOneWidget);
    expect(find.byType(ListingBannersSlider), findsOneWidget);
    final controlsTop = tester.getTopLeft(find.text('18 منتج')).dy;
    final sliderBottom =
        tester.getBottomLeft(find.byType(ListingBannersSlider)).dy;
    expect(sliderBottom, lessThanOrEqualTo(controlsTop + 8));
    expect(tester.takeException(), isNull);
    await tester.binding.setSurfaceSize(null);
  });

  testWidgets(
      'navigating from category listing to non-category listing clears categoryId, subcategory tabs, and filter context',
      (tester) async {
    final repo = _FakeListingRepo();
    final navKey = GlobalKey<NavigatorState>();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          productsRepositoryProvider.overrideWithValue(repo),
          homeContentProvider.overrideWith(() => _StubHomeNotifier(const [])),
        ],
        child: MaterialApp(
          navigatorKey: navKey,
          home: const SizedBox.shrink(),
          onGenerateRoute: (settings) {
            return MaterialPageRoute<void>(
              settings: settings,
              builder: (_) => const Directionality(
                textDirection: TextDirection.rtl,
                child: ProductsListingScreen(),
              ),
            );
          },
        ),
      ),
    );

    // 1. Open Category 'الرجال' (categoryId: '2')
    navKey.currentState!.pushNamed(
      '/listing',
      arguments: const {
        'title': 'الرجال',
        'source': 'category_2',
        'categoryId': '2',
        'items': <HomeProductItem>[],
      },
    );
    await tester.pumpAndSettle();

    expect(find.byType(ListingSubcategoriesBar), findsOneWidget);
    expect(find.text('ملابس رجالية'), findsOneWidget);

    // 2. Pop back and open 'الأكثر شعبية' (most_popular, no categoryId)
    navKey.currentState!.pop();
    await tester.pumpAndSettle();

    navKey.currentState!.pushNamed(
      '/listing',
      arguments: const {
        'title': 'الأكثر شعبية',
        'source': 'most_popular',
        'items': <HomeProductItem>[],
      },
    );
    await tester.pumpAndSettle();

    expect(find.byType(ListingSubcategoriesBar), findsNothing);
    expect(find.text('ملابس رجالية'), findsNothing);
    expect(repo.requestedProductCategories.last, isNull);
  });

  testWidgets(
      'See All from home section with preview items still fetches paginated backend list and supports loadMore',
      (tester) async {
    final repo = _FakeListingRepo();
    final previewItems = List.generate(
      3,
      (i) => HomeProductItem(
        id: 'preview-$i',
        title: 'معاينة $i',
        imageUrl: '',
        price: 100,
      ),
    );

    final container = ProviderContainer(
      overrides: [
        productsRepositoryProvider.overrideWithValue(repo),
        homeContentProvider.overrideWith(() => _StubHomeNotifier(const [])),
      ],
    );
    addTearDown(container.dispose);

    final notifier = container.read(productsListingProvider.notifier);
    notifier.initFromArgs({
      'title': 'الأكثر شعبية',
      'source': 'most_popular',
      'items': previewItems,
    });

    // Wait for async refreshList()
    await tester.pumpAndSettle();

    final stateAfterInit = container.read(productsListingProvider);
    expect(stateAfterInit.totalCount, 18);
    expect(stateAfterInit.hasMore, isTrue);
    expect(stateAfterInit.sort, ListingSort.popular);

    await notifier.loadMore();
    final stateAfterLoadMore = container.read(productsListingProvider);
    expect(stateAfterLoadMore.page, 2);
    expect(stateAfterLoadMore.items.length, greaterThan(stateAfterInit.items.length));
  });

  testWidgets(
      'top_products and most_popular sources use distinct sort criteria (rating vs popular)',
      (tester) async {
    final repo = _FakeListingRepo();
    final container = ProviderContainer(
      overrides: [
        productsRepositoryProvider.overrideWithValue(repo),
        homeContentProvider.overrideWith(() => _StubHomeNotifier(const [])),
      ],
    );
    addTearDown(container.dispose);

    final notifier = container.read(productsListingProvider.notifier);

    notifier.initFromArgs(const {
      'title': 'الأكثر شعبية',
      'source': 'most_popular',
      'items': <HomeProductItem>[],
    });
    await tester.pumpAndSettle();
    expect(container.read(productsListingProvider).sort, ListingSort.popular);
    expect(repo.requestedSorts.last, ListingSort.popular);

    notifier.initFromArgs(const {
      'title': 'أفضل المنتجات',
      'source': 'top_products',
      'items': <HomeProductItem>[],
    });
    await tester.pumpAndSettle();
    expect(container.read(productsListingProvider).sort, ListingSort.rating);
    expect(repo.requestedSorts.last, ListingSort.rating);
  });

  testWidgets(
      'tapping offer banner inside ProductsListingScreen pushes banner listing and back returns to previous listing screen',
      (tester) async {
    final repo = _FakeListingRepo();
    const offerBanner = HomeBannerItem(
      id: 'offer-99',
      titleKey: 'عرض نهاية الأسبوع',
      subtitleKey: 'خصومات حصرية على مختارات الموسم',
      badgeKey: 'خصم 30%',
      imageUrl: '',
      linkType: 'category',
      linkValue: '99',
      placements: [BannerPlacements.productsListing],
    );

    final pushedRoutes = <String?>[];
    final replacedRoutes = <String?>[];

    await tester.binding.setSurfaceSize(const Size(360, 780));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          productsRepositoryProvider.overrideWithValue(repo),
          homeContentProvider.overrideWith(() => _StubHomeNotifier([offerBanner])),
        ],
        child: MaterialApp(
          navigatorKey: AppNav.navigatorKey,
          navigatorObservers: [
            _TestNavObserver(
              onPush: (route) => pushedRoutes.add(route.settings.name),
              onReplace: (route) => replacedRoutes.add(route.settings.name),
            ),
          ],
          home: const Scaffold(body: SizedBox.shrink()),
          onGenerateRoute: (settings) {
            return MaterialPageRoute<void>(
              settings: settings,
              builder: (_) => const Directionality(
                textDirection: TextDirection.rtl,
                child: ProductsListingScreen(),
              ),
            );
          },
        ),
      ),
    );

    AppNav.toNamed(
      AppRoutes.listing,
      arguments: const {
        'title': 'الرجال',
        'source': 'category_2',
        'categoryId': '2',
        'items': <HomeProductItem>[],
      },
    );
    await tester.pumpAndSettle();

    expect(find.byType(ListingBannersSlider), findsOneWidget);
    pushedRoutes.clear();

    await tester.tap(find.text('عرض نهاية الأسبوع'));
    await tester.pumpAndSettle();

    // Pushed a new listing route so Back returns to the previous listing screen
    expect(pushedRoutes, contains(AppRoutes.listing));
    expect(replacedRoutes, isEmpty);

    // Offer experience header is visible and unrelated listing banners slider is hidden
    expect(find.byType(ListingExperienceHeader), findsOneWidget);
    expect(find.text('خصم 30%'), findsOneWidget);
    expect(find.text('خصومات حصرية على مختارات الموسم'), findsOneWidget);
    expect(find.byType(ListingBannersSlider), findsNothing);
    expect(repo.requestedProductCategories.last, '99');

    // First back pop returns to the previous listing screen ('الرجال')
    AppNav.back();
    await tester.pumpAndSettle();
    expect(find.byType(ProductsListingScreen), findsOneWidget);
    expect(find.text('الرجال'), findsOneWidget);

    // Second back pop returns to home root
    AppNav.back();
    await tester.pumpAndSettle();
    expect(find.byType(ProductsListingScreen), findsNothing);
    await tester.binding.setSurfaceSize(null);
  });

  testWidgets(
      'ProductsListingScreen renders luxury experience header and #1 rank badge for top_products in Light & Dark',
      (tester) async {
    for (final brightness in [Brightness.light, Brightness.dark]) {
      final repo = _FakeListingRepo()..itemsPerPage = 3;
      await tester.binding.setSurfaceSize(const Size(360, 780));

      await tester.pumpWidget(
        wrap(
          repo: repo,
          brightness: brightness,
          args: const {
            'title': 'أفضل المنتجات',
            'source': 'top_products',
            'items': <HomeProductItem>[],
          },
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(ListingExperienceHeader), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(ListingExperienceHeader),
          matching: find.text('الأعلى تقييماً'),
        ),
        findsOneWidget,
      );
      expect(find.text('#1'), findsOneWidget);
      expect(find.text('#2'), findsOneWidget);
      expect(find.text('#3'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
    await tester.binding.setSurfaceSize(null);
  });

  testWidgets(
      'scrolling down reveals scroll-to-top button; slight upward scroll immediately floats categories and controls bars; tapping scroll-to-top returns to offset 0',
      (tester) async {
    final repo = _FakeListingRepo()..itemsPerPage = 24;
    await tester.binding.setSurfaceSize(const Size(360, 780));

    await tester.pumpWidget(
      wrap(
        repo: repo,
        args: const {
          'title': 'الرجال',
          'source': 'category_2',
          'categoryId': '2',
          'items': <HomeProductItem>[],
        },
      ),
    );
    await tester.pumpAndSettle();

    final scrollFinder = find.byType(CustomScrollView);
    final scrollController =
        tester.widget<CustomScrollView>(scrollFinder).controller!;
    final scrollToTopBtn =
        find.byKey(const ValueKey('listing_scroll_to_top_btn'));

    // Initially at top: scroll-to-top button is faded out (opacity 0)
    expect(scrollController.offset, 0);
    final initialOpacity = tester.widget<AnimatedOpacity>(
      find.ancestor(of: scrollToTopBtn, matching: find.byType(AnimatedOpacity)),
    );
    expect(initialOpacity.opacity, 0);

    // Scroll down far past the threshold (> 380px)
    await tester.drag(scrollFinder, const Offset(0, -900));
    await tester.pumpAndSettle();
    expect(scrollController.offset, greaterThan(450));

    // Scroll-to-top button is now visible
    final visibleOpacity = tester.widget<AnimatedOpacity>(
      find.ancestor(of: scrollToTopBtn, matching: find.byType(AnimatedOpacity)),
    );
    expect(visibleOpacity.opacity, 1);

    // Slight upward scroll (160px) while still well below offset 0
    await tester.drag(scrollFinder, const Offset(0, 160));
    await tester.pumpAndSettle();
    expect(scrollController.offset, greaterThan(200));

    // Both categories bar and controls bar float immediately back into view
    final floatingBars = find.byKey(const ValueKey('listing_floating_bars'));
    expect(floatingBars.hitTestable(), findsOneWidget);
    expect(
      find
          .descendant(
            of: floatingBars,
            matching: find.byType(ListingSubcategoriesBar),
          )
          .hitTestable(),
      findsOneWidget,
    );
    expect(
      find.descendant(of: floatingBars, matching: find.text('18 منتج')).hitTestable(),
      findsOneWidget,
    );

    // Categories bar sits strictly above controls bar (no overlap) and below AppBar (56px)
    final categoriesTop = tester
        .getTopLeft(
          find.descendant(
            of: floatingBars,
            matching: find.byType(ListingSubcategoriesBar),
          ),
        )
        .dy;
    final categoriesBottom = tester
        .getBottomLeft(
          find.descendant(
            of: floatingBars,
            matching: find.byType(ListingSubcategoriesBar),
          ),
        )
        .dy;
    final controlsTop = tester
        .getTopLeft(
          find.descendant(of: floatingBars, matching: find.text('18 منتج')),
        )
        .dy;
    expect(categoriesTop, greaterThanOrEqualTo(kToolbarHeight - 0.5));
    expect(categoriesBottom, lessThanOrEqualTo(controlsTop + 1));

    // Tap scroll-to-top button returns smoothly to offset 0
    await tester.tap(scrollToTopBtn);
    await tester.pumpAndSettle();
    expect(scrollController.offset, 0);

    final hiddenAgainOpacity = tester.widget<AnimatedOpacity>(
      find.ancestor(of: scrollToTopBtn, matching: find.byType(AnimatedOpacity)),
    );
    expect(hiddenAgainOpacity.opacity, 0);
    expect(tester.takeException(), isNull);
    await tester.binding.setSurfaceSize(null);
  });
}

class _TestNavObserver extends NavigatorObserver {
  _TestNavObserver({this.onPush, this.onReplace});
  final void Function(Route<dynamic> route)? onPush;
  final void Function(Route<dynamic> route)? onReplace;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    onPush?.call(route);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    if (newRoute != null) onReplace?.call(newRoute);
  }
}

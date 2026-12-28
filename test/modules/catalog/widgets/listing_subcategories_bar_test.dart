import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/core/di/core_providers.dart';
import 'package:rwnaqk_frontend/modules/catalog/controllers/products_listing_service.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/filter_facets_model.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/repositories/products_repository.dart';
import 'package:rwnaqk_frontend/modules/catalog/providers/catalog_providers.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/listing_subcategories_bar.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_product_item.dart';

class _EmptyCategoryRepo implements IProductsRepository {
  final List<List<int>?> capturedCategoryIds = [];
  final List<String?> capturedCategoryId = [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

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
    capturedCategoryId.add(categoryId);
    capturedCategoryIds.add(categoryIds);
    return const ProductsEnvelopeResult(
      items: <HomeProductItem>[],
      pagination: PaginationMeta(
        currentPage: 1,
        perPage: 10,
        total: 0,
        lastPage: 1,
      ),
    );
  }
}

void main() {
  testWidgets(
    'ListingSubcategoriesBar shows All, Back when drilled down, and switches highlight on leaf selection',
    (tester) async {
      var allTapped = false;
      var backTapped = false;
      CategoryFacetItem? selectedCat;

      const categories = [
        CategoryFacetItem(id: 1, name: 'فساتين', hasChildren: true),
        CategoryFacetItem(id: 2, name: 'أحذية', hasChildren: false),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: ListingSubcategoriesBar(
                categories: categories,
                showAllPill: true,
                showBackButton: true,
                selectedCategoryId: 2,
                onSelect: (cat) => selectedCat = cat,
                onSelectAll: () => allTapped = true,
                onBack: () => backTapped = true,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('رجوع'), findsOneWidget);
      expect(find.text('الكل'), findsOneWidget);
      expect(find.text('فساتين'), findsOneWidget);
      expect(find.text('أحذية'), findsOneWidget);

      await tester.tap(find.text('رجوع'));
      await tester.pumpAndSettle();
      expect(backTapped, isTrue);

      await tester.tap(find.text('الكل'));
      await tester.pumpAndSettle();
      expect(allTapped, isTrue);

      await tester.tap(find.text('أحذية'));
      await tester.pumpAndSettle();
      expect(selectedCat?.id, 2);
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'clearFilters clears sheet filters without wiping active category tab',
    () async {
      final container = ProviderContainer(
        overrides: [
          productsRepositoryProvider.overrideWithValue(_EmptyCategoryRepo()),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(tabProductsListingProvider.notifier);
      notifier.initFromArgs(const {'title': 'منتجاتنا', 'source': 'all'});
      await Future<void>.delayed(Duration.zero);

      await notifier.onOuterCategoryTap(
        const CategoryFacetItem(id: 50, name: 'أدوات الخبز', hasChildren: false),
      );
      expect(container.read(tabProductsListingProvider).categoryId, '50');
      expect(container.read(tabProductsListingProvider).title, 'أدوات الخبز');
      expect(container.read(tabProductsListingProvider).source, 'all');

      notifier.clearFilters();
      await Future<void>.delayed(Duration.zero);

      final afterClear = container.read(tabProductsListingProvider);
      expect(afterClear.categoryId, '50');
      expect(afterClear.selectedLeafCategoryId, 50);
      expect(afterClear.title, 'أدوات الخبز');
      expect(afterClear.activeFilterCount, 0);
    },
  );

  test(
    'onOuterCategoryBack and onOuterAllCategoriesTap return to initial entry category instead of all products',
    () async {
      final container = ProviderContainer(
        overrides: [
          productsRepositoryProvider.overrideWithValue(_EmptyCategoryRepo()),
        ],
      );
      addTearDown(container.dispose);

      final provider = productsListingFamily(9001);
      final sub = container.listen(provider, (_, _) {});
      addTearDown(sub.close);
      final notifier = container.read(provider.notifier);
      notifier.initFromArgs(const {
        'title': 'نسائي',
        'source': 'category_10',
        'categoryId': '10',
      });
      await Future<void>.delayed(Duration.zero);

      // Drill into a second-level category with children
      await notifier.onOuterCategoryTap(
        const CategoryFacetItem(id: 20, name: 'فساتين', hasChildren: true),
      );
      expect(container.read(provider).categoryId, '20');
      expect(container.read(provider).title, 'فساتين');

      // Go back one level -> MUST return to initial category '10' ('نسائي'), NOT null / 'منتجاتنا'
      await notifier.onOuterCategoryBack();
      final backState = container.read(provider);
      expect(backState.categoryId, '10');
      expect(backState.title, 'نسائي');
      expect(backState.source, 'category_10');
      expect(backState.categoryPath, isEmpty);

      // Tap a leaf category then tap "All" -> MUST return to initial category '10' ('نسائي')
      await notifier.onOuterCategoryTap(
        const CategoryFacetItem(id: 30, name: 'فساتين سهرة', hasChildren: false),
      );
      expect(container.read(provider).categoryId, '30');
      expect(container.read(provider).selectedLeafCategoryId, 30);

      await notifier.onOuterAllCategoriesTap();
      final allState = container.read(provider);
      expect(allState.categoryId, '10');
      expect(allState.title, 'نسائي');
      expect(allState.source, 'category_10');
      expect(allState.selectedLeafCategoryId, isNull);
    },
  );

  test(
    'multi-select leaf category tabs toggle cleanly and pass sorted categoryIds to repository',
    () async {
      final repo = _EmptyCategoryRepo();
      final container = ProviderContainer(
        overrides: [
          productsRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(container.dispose);

      final provider = productsListingFamily(9002);
      final sub = container.listen(provider, (_, _) {});
      addTearDown(sub.close);
      final notifier = container.read(provider.notifier);

      notifier.initFromArgs(const {
        'title': 'نسائي',
        'source': 'category_10',
        'categoryId': '10',
      });
      await Future<void>.delayed(Duration.zero);

      // Select first leaf
      await notifier.onOuterCategoryTap(
        const CategoryFacetItem(id: 31, name: 'عبايات', hasChildren: false),
      );
      expect(container.read(provider).selectedLeafCategoryIds, {31});
      expect(repo.capturedCategoryId.last, '31');
      expect(repo.capturedCategoryIds.last, isNull);

      // Select second leaf on same level
      await notifier.onOuterCategoryTap(
        const CategoryFacetItem(id: 30, name: 'فساتين', hasChildren: false),
      );
      expect(container.read(provider).selectedLeafCategoryIds, {30, 31});
      expect(container.read(provider).title, 'نسائي (2)');
      expect(repo.capturedCategoryIds.last, [30, 31]);
      expect(repo.capturedCategoryId.last, isNull);

      // Toggle first leaf off -> single remaining leaf
      await notifier.onOuterCategoryTap(
        const CategoryFacetItem(id: 31, name: 'عبايات', hasChildren: false),
      );
      expect(container.read(provider).selectedLeafCategoryIds, {30});
      expect(repo.capturedCategoryId.last, '30');
      expect(repo.capturedCategoryIds.last, isNull);

      // Toggle last leaf off -> returns cleanly to initial entry category
      await notifier.onOuterCategoryTap(
        const CategoryFacetItem(id: 30, name: 'فساتين', hasChildren: false),
      );
      final restored = container.read(provider);
      expect(restored.selectedLeafCategoryIds, isEmpty);
      expect(restored.categoryId, '10');
      expect(restored.title, 'نسائي');
      expect(restored.source, 'category_10');
    },
  );
}

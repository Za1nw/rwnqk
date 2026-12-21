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
    'clearFilters resets category selection back to all products when browsing from tab (source=all)',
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

      final resetState = container.read(tabProductsListingProvider);
      expect(resetState.categoryId, isNull);
      expect(resetState.selectedLeafCategoryId, isNull);
      expect(resetState.categoryPath, isEmpty);
      expect(resetState.title, 'منتجاتنا');
      expect(resetState.activeFilterCount, 0);
    },
  );
}

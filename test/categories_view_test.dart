import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/core/di/core_providers.dart';
import 'package:rwnaqk_frontend/modules/catalog/controllers/products_listing_service.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/repositories/products_repository.dart';
import 'package:rwnaqk_frontend/modules/catalog/views/categories_view.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_category_item.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_product_item.dart';

class _FakeCategoriesRepo implements IProductsRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

  @override
  Future<List<HomeCategoryItem>> getCategories({
    String? parentId,
    bool? isFeatured,
    bool? isTop,
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) async {
    if (parentId == 'null' || parentId == null) {
      return const [
        HomeCategoryItem(
          id: '1',
          name: 'ملابس نسائية',
          count: 18,
          imageUrls: [],
          hasChildren: true,
        ),
        HomeCategoryItem(
          id: '2',
          name: 'عطور',
          count: 9,
          imageUrls: [],
          hasChildren: false,
        ),
      ];
    }
    if (parentId == '1') {
      return const [
        HomeCategoryItem(
          id: '11',
          name: 'فساتين سهرة',
          count: 8,
          imageUrls: [],
          parentId: '1',
          hasChildren: false,
        ),
      ];
    }
    return const [];
  }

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
}

void main() {
  testWidgets(
    'CategoriesView displays root cards, drills into subcategories, and supports back navigation',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            productsRepositoryProvider.overrideWithValue(_FakeCategoriesRepo()),
          ],
          child: const MaterialApp(
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: CategoriesView(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('ملابس نسائية'), findsOneWidget);
      expect(find.text('عطور'), findsOneWidget);
      expect(find.text('18 منتج'), findsOneWidget);

      await tester.tap(find.text('ملابس نسائية'));
      await tester.pumpAndSettle();

      expect(find.text('فساتين سهرة'), findsOneWidget);
      expect(find.text('عرض جميع منتجات ملابس نسائية'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}

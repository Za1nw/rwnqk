import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/core/di/core_providers.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/translations/maps/shop_translations.dart';
import 'package:rwnaqk_frontend/modules/catalog/controllers/product_details_service.dart';
import 'package:rwnaqk_frontend/modules/catalog/controllers/products_listing_service.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/providers/fake_products_remote_data_source.dart';
import 'package:rwnaqk_frontend/modules/catalog/providers/catalog_providers.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_product_item.dart';

class _SimilarProductsFakeRepo extends FakeProductsRepository {
  _SimilarProductsFakeRepo({
    this.product,
    this.byCategory = const {},
    this.throwOnGetProducts = false,
    this.getProductsCompleter,
  });

  final HomeProductItem? product;
  final Map<String?, List<HomeProductItem>> byCategory;
  final bool throwOnGetProducts;
  final Completer<List<HomeProductItem>>? getProductsCompleter;
  final List<String?> requestedCategoryIds = [];

  @override
  Future<HomeProductItem?> getProductById(String id) async => product;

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
    requestedCategoryIds.add(categoryId);
    if (getProductsCompleter != null) {
      return getProductsCompleter!.future;
    }
    if (throwOnGetProducts) {
      throw Exception('Network error');
    }
    return byCategory[categoryId] ?? const [];
  }
}

void main() {
  setUp(() {
    dotenv.loadFromString(
      envString: 'ENABLE_MOCK_DATA=false\nAPP_ENV=development\nAPI_BASE_URL=http://127.0.0.1:8000',
    );
  });

  group('Product Details Similar Products', () {
    test('translation keys exist for Arabic and English', () {
      expect(
        enShopTranslations[Tk.productDetailsSimilarProducts],
        'Similar products',
      );
      expect(
        arShopTranslations[Tk.productDetailsSimilarProducts],
        'منتجات مشابهة',
      );
    });

    test(
      'HomeProductItem parses categoryId from categories list or category_id',
      () {
        final fromCategories = HomeProductItem.fromJson({
          'id': 10,
          'name': 'Dress',
          'price': 100,
          'categories': [
            {'id': 42, 'name': 'Dresses'},
          ],
        });
        expect(fromCategories.categoryId, '42');

        final fromCategoryId = HomeProductItem.fromJson({
          'id': 11,
          'name': 'Shoes',
          'price': 80,
          'category_id': 7,
        });
        expect(fromCategoryId.categoryId, '7');
      },
    );

    test('ProductDetailsService.excludeCurrentProduct excludes matching id or productId', () {
      final service = ProductDetailsService();
      const items = [
        HomeProductItem(id: '10', title: 'Current', imageUrl: '', price: 10),
        HomeProductItem(
          id: 'line_1',
          originalProductId: '10',
          title: 'Variant of current',
          imageUrl: '',
          price: 10,
        ),
        HomeProductItem(id: '20', title: 'Other', imageUrl: '', price: 20),
      ];

      final filtered = service.excludeCurrentProduct(items, '10');
      expect(filtered.map((e) => e.id).toList(), ['20']);
    });

    test('ProductDetailsNotifier loads similar products by categoryId and excludes current product', () async {
      const current = HomeProductItem(
        id: '10',
        title: 'Current Product',
        imageUrl: '',
        price: 50,
        categoryId: '5',
      );
      const similar1 = HomeProductItem(
        id: '11',
        title: 'Similar 1',
        imageUrl: '',
        price: 55,
        categoryId: '5',
      );
      const similar2 = HomeProductItem(
        id: '12',
        title: 'Similar 2',
        imageUrl: '',
        price: 60,
        categoryId: '5',
      );

      final repo = _SimilarProductsFakeRepo(
        product: current,
        byCategory: {
          '5': [current, similar1, similar2],
        },
      );

      final container = ProviderContainer(
        overrides: [productsRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);

      await container
          .read(productDetailsFamily('10').notifier)
          .loadProduct(initialItem: current);

      final state = container.read(productDetailsFamily('10'));
      expect(repo.requestedCategoryIds, ['5']);
      expect(state.recommended.map((e) => e.id).toList(), ['11', '12']);
      expect(state.isLoadingSimilar, isFalse);
    });

    test('ProductDetailsNotifier exposes isLoadingSimilar while loading and clears it when empty', () async {
      const current = HomeProductItem(
        id: '10',
        title: 'Current Product',
        imageUrl: '',
        price: 50,
        categoryId: '5',
      );
      final completer = Completer<List<HomeProductItem>>();
      final repo = _SimilarProductsFakeRepo(
        product: current,
        getProductsCompleter: completer,
      );

      final container = ProviderContainer(
        overrides: [productsRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);

      final future = container
          .read(productDetailsFamily('10').notifier)
          .loadProduct(initialItem: current);

      // Pump microtasks so getProductById finishes and background fetch starts
      await Future<void>.delayed(Duration.zero);

      final loadingState = container.read(productDetailsFamily('10'));
      expect(loadingState.isLoading, isFalse);
      expect(loadingState.isLoadingSimilar, isTrue);
      expect(loadingState.recommended, isEmpty);

      completer.complete(const []);
      await future;

      final doneState = container.read(productDetailsFamily('10'));
      expect(doneState.isLoadingSimilar, isFalse);
      expect(doneState.recommended, isEmpty);
    });

    test('ProductDetailsNotifier falls back to filtered args recommended when repo fails', () async {
      const current = HomeProductItem(
        id: '10',
        title: 'Current Product',
        imageUrl: '',
        price: 50,
        categoryId: '5',
      );
      const fallbackItem = HomeProductItem(
        id: '99',
        title: 'Fallback Similar',
        imageUrl: '',
        price: 45,
      );

      final repo = _SimilarProductsFakeRepo(
        product: current,
        throwOnGetProducts: true,
      );

      final container = ProviderContainer(
        overrides: [productsRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);

      await container
          .read(productDetailsFamily('10').notifier)
          .loadProduct(
            initialItem: current,
            args: {
              'recommended': [current, fallbackItem],
            },
          );

      final state = container.read(productDetailsFamily('10'));
      expect(state.recommended.map((e) => e.id).toList(), ['99']);
    });
  });
}

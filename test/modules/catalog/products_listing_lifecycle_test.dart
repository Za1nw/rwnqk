import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/core/di/core_providers.dart';
import 'package:rwnaqk_frontend/modules/catalog/controllers/products_listing_service.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/discovery_products_repository.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/filter_facets_model.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/repositories/products_repository.dart';
import 'package:rwnaqk_frontend/modules/catalog/providers/catalog_providers.dart';
import 'package:rwnaqk_frontend/modules/catalog/providers/discovery_providers.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_product_item.dart';

HomeProductItem _item(int id) =>
    HomeProductItem(id: '$id', title: 'Product $id', imageUrl: '', price: 100);
ProductsEnvelopeResult _legacyPage(int page) => ProductsEnvelopeResult(
  items: [_item(page)],
  pagination: PaginationMeta(
    currentPage: page,
    lastPage: 3,
    perPage: 1,
    total: 3,
  ),
);
DiscoveryPageResult _discoveryPage() => DiscoveryPageResult(
  status: DiscoveryPageStatus.ok,
  items: [_item(1)],
  discoverySessionId: 'session',
  nextCursor: 'next',
  hasMore: true,
);

class _LegacyRepo implements IProductsRepository {
  Completer<ProductsEnvelopeResult> pending = Completer();
  final tokens = <CancelToken?>[];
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
    tokens.add(cancelToken);
    if (page == 1) return _legacyPage(1);
    return pending.future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _DiscoveryRepo implements IDiscoveryProductsRepository {
  Completer<DiscoveryPageResult> pending = Completer();
  final tokens = <CancelToken?>[];
  @override
  Future<DiscoveryPageResult> discover({
    int limit = 10,
    String? categoryId,
    int? brandId,
    bool? inStock,
    String? discoverySessionId,
    String? cursor,
    bool refresh = false,
    CancelToken? cancelToken,
  }) async {
    tokens.add(cancelToken);
    if (cursor == null) return _discoveryPage();
    return pending.future;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final discovery in [false, true]) {
    for (final failure in [false, true]) {
      test(
        'discovery=$discovery late failure=$failure after auto-dispose',
        () async {
          final legacy = _LegacyRepo();
          final disc = _DiscoveryRepo();
          final container = ProviderContainer.test(
            overrides: [
              productsRepositoryProvider.overrideWithValue(legacy),
              discoveryProductsRepositoryProvider.overrideWithValue(disc),
              discoveryEnabledProvider.overrideWithValue(discovery),
            ],
          );
          final provider = productsListingFamily(42);
          final sub = container.listen(provider, (_, _) {});
          final notifier = container.read(provider.notifier);
          await notifier.refreshList();
          final operation = notifier.loadMore();
          final completion = expectLater(operation, completes);
          final token = discovery ? disc.tokens.last : legacy.tokens.last;
          expect(token, isNotNull);
          sub.close();
          await container.pump();
          expect(token!.isCancelled, isTrue);
          // Deliberately ignore cancellation to verify late repository completions.
          if (failure) {
            if (discovery) {
              disc.pending.completeError(Exception('late failure'));
            } else {
              legacy.pending.completeError(Exception('late failure'));
            }
          } else {
            if (discovery) {
              disc.pending.complete(_discoveryPage());
            } else {
              legacy.pending.complete(_legacyPage(2));
            }
          }
          await completion;
          await expectLater(notifier.loadMore(), completes);
        },
      );
    }
    test(
      'discovery=$discovery refresh supersedes pagination and failure can retry',
      () async {
        final legacy = _LegacyRepo();
        final disc = _DiscoveryRepo();
        final container = ProviderContainer.test(
          overrides: [
            productsRepositoryProvider.overrideWithValue(legacy),
            discoveryProductsRepositoryProvider.overrideWithValue(disc),
            discoveryEnabledProvider.overrideWithValue(discovery),
          ],
        );
        final notifier = container.read(productsListingProvider.notifier);
        await notifier.refreshList();
        final old = notifier.loadMore();
        final oldToken = discovery ? disc.tokens.last : legacy.tokens.last;
        await notifier.refreshList();
        expect(oldToken!.isCancelled, isTrue);
        expect(container.read(productsListingProvider).isLoadingMore, isFalse);
        final oldLegacy = legacy.pending;
        final oldDisc = disc.pending;
        legacy.pending = Completer();
        disc.pending = Completer();
        final current = notifier.loadMore();
        if (discovery) {
          oldDisc.completeError(Exception('obsolete'));
        } else {
          oldLegacy.completeError(Exception('obsolete'));
        }
        await old;
        expect(container.read(productsListingProvider).isLoadingMore, isTrue);
        if (discovery) {
          disc.pending.completeError(Exception('network failure'));
        } else {
          legacy.pending.completeError(Exception('network failure'));
        }
        await current;
        expect(container.read(productsListingProvider).isLoadingMore, isFalse);
        expect(
          container.read(productsListingProvider).items.single.productId,
          '1',
        );
        expect(container.read(productsListingProvider).hasMore, isTrue);
        legacy.pending = Completer();
        disc.pending = Completer();
        final retry = notifier.loadMore();
        expect(container.read(productsListingProvider).isLoadingMore, isTrue);
        if (discovery) {
          disc.pending.complete(_discoveryPage());
        } else {
          legacy.pending.complete(_legacyPage(2));
        }
        await retry;
        expect(container.read(productsListingProvider).page, 2);
        expect(container.read(productsListingProvider).isLoadingMore, isFalse);
      },
    );
  }
}

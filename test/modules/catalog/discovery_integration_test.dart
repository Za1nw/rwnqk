import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/core/di/core_providers.dart';
import 'package:rwnaqk_frontend/core/network/api_client.dart';
import 'package:rwnaqk_frontend/core/network/api_exceptions.dart';
import 'package:rwnaqk_frontend/core/services/auth/models/auth_session_state.dart';
import 'package:rwnaqk_frontend/core/services/firebase/models/app_remote_config.dart';
import 'package:rwnaqk_frontend/modules/catalog/controllers/products_listing_service.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/discovery_event_batch_queue.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/discovery_event_flusher.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/discovery_products_repository.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/engaged_view_timer.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/filter_facets_model.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/product_collection_item.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/product_review.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/repositories/products_repository.dart';
import 'package:rwnaqk_frontend/modules/catalog/providers/catalog_providers.dart';
import 'package:rwnaqk_frontend/modules/catalog/providers/discovery_providers.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/app_filter_sheet.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/listing_controls_bar.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/listing_impression_tracker.dart';
import 'package:rwnaqk_frontend/modules/customer/data/models/customer_model.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_category_item.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_product_item.dart';

HomeProductItem _item(int id) => HomeProductItem(
      id: '$id',
      title: 'Product $id',
      imageUrl: '',
      price: 100.0 + id,
      discountPercent: 10,
      stockQty: 5,
    );

class _FakeDiscoveryRepo implements IDiscoveryProductsRepository {
  final List<Map<String, dynamic>> calls = [];
  bool returnDisabled = false;
  bool returnExpiredOnCursor = false;
  bool returnNotFoundOnCursor = false;

  @override
  Future<DiscoveryPageResult> discover({
    int limit = 10,
    String? categoryId,
    int? brandId,
    bool? inStock,
    bool? hasDiscount,
    double? minDiscount,
    String? discoverySessionId,
    String? cursor,
    bool refresh = false,
    CancelToken? cancelToken,
  }) async {
    calls.add({
      'limit': limit,
      'categoryId': categoryId,
      'brandId': brandId,
      'inStock': inStock,
      'hasDiscount': hasDiscount,
      'minDiscount': minDiscount,
      'discoverySessionId': discoverySessionId,
      'cursor': cursor,
      'refresh': refresh,
    });

    if (returnDisabled) {
      return const DiscoveryPageResult(status: DiscoveryPageStatus.disabled);
    }

    if (cursor == null) {
      return DiscoveryPageResult(
        status: DiscoveryPageStatus.ok,
        discoverySessionId: 'sess-${calls.length}',
        nextCursor: 'cur-page-2',
        hasMore: true,
        items: [_item(1), _item(2), _item(3)],
      );
    }

    if (returnExpiredOnCursor) {
      return DiscoveryPageResult(
        status: DiscoveryPageStatus.sessionExpired,
        discoverySessionId: discoverySessionId,
      );
    }

    if (returnNotFoundOnCursor) {
      return DiscoveryPageResult(
        status: DiscoveryPageStatus.sessionNotFound,
        discoverySessionId: discoverySessionId,
      );
    }

    // Intentionally include duplicate id=2 to verify client-side dedup.
    return DiscoveryPageResult(
      status: DiscoveryPageStatus.ok,
      discoverySessionId: discoverySessionId,
      nextCursor: null,
      hasMore: false,
      items: [_item(2), _item(4), _item(5)],
    );
  }
}

class _FakeLegacyRepo implements IProductsRepository {
  int getProductsWithFacetsCalls = 0;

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
    getProductsWithFacetsCalls++;
    return ProductsEnvelopeResult(
      items: [_item(101), _item(102)],
      pagination: const PaginationMeta(
        currentPage: 1,
        lastPage: 1,
        perPage: 10,
        total: 2,
      ),
    );
  }

  @override
  Future<void> addProductReview({
    required String productId,
    required double rating,
    required String comment,
  }) async {}

  @override
  Future<List<BrandFacetItem>> getBrands({
    String? search,
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) async =>
      const [];

  @override
  Future<List<HomeCategoryItem>> getCategories({
    String? parentId,
    bool? isFeatured,
    bool? isTop,
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) async =>
      const [];

  @override
  Future<List<HomeCategoryItem>> getCategoryAncestors(
    String categoryId, {
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) async =>
      const [];

  @override
  Future<ProductCollectionDetailsResult> getCollectionDetails(
    String slug, {
    int page = 1,
    int perPage = 12,
    CancelToken? cancelToken,
  }) =>
      throw UnimplementedError();

  @override
  Future<PaginatedCollectionsResult> getCollections({
    String? search,
    int page = 1,
    int perPage = 10,
    CancelToken? cancelToken,
  }) =>
      throw UnimplementedError();

  @override
  Future<HomeProductItem?> getProductById(String id) async => _item(1);

  @override
  Future<List<ProductReview>> getProductReviews(
    String productId, {
    rawReviews,
  }) async =>
      const [];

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
  void invalidateCache({
    bool categories = true,
    bool brands = true,
    bool facets = true,
  }) {}

  @override
  Future<List<HomeProductItem>> searchProducts(
    String query, {
    CancelToken? cancelToken,
  }) async =>
      const [];
}

class _MutableAuthNotifier extends AuthSessionNotifier {
  _MutableAuthNotifier(this._initial);
  final AuthSessionState _initial;

  @override
  AuthSessionState build() => _initial;

  void switchCustomer(int? customerId) {
    state = customerId == null
        ? const AuthSessionState(status: AuthSessionStatus.guest)
        : AuthSessionState(
            status: AuthSessionStatus.authenticated,
            customer: CustomerModel(id: customerId, fullName: 'User $customerId'),
          );
  }
}

class _MutablePrivacyNotifier extends DiscoveryPrivacyNotifier {
  @override
  DiscoveryPrivacyState build() => const DiscoveryPrivacyState();

  void setLocalOptOut(bool value) {
    state = state.copyWith(isOptedOut: value);
  }
}

void main() {
  test('ProductsListingNotifier uses Discovery API, cursor pagination, and deduplicates', () async {
    final discRepo = _FakeDiscoveryRepo();
    final legacyRepo = _FakeLegacyRepo();

    final container = ProviderContainer(
      overrides: [
        discoveryEnabledProvider.overrideWithValue(true),
        discoveryProductsRepositoryProvider.overrideWithValue(discRepo),
        productsRepositoryProvider.overrideWithValue(legacyRepo),
      ],
    );
    addTearDown(container.dispose);

    final notifier = container.read(productsListingProvider.notifier);
    await notifier.refreshList();

    expect(discRepo.calls.length, 1);
    expect(legacyRepo.getProductsWithFacetsCalls, 0);
    expect(notifier.isUsingDiscovery, isTrue);
    expect(container.read(productsListingProvider).items.map((e) => e.productId), ['1', '2', '3']);

    await notifier.loadMore();

    expect(discRepo.calls.length, 2);
    expect(discRepo.calls[1]['discoverySessionId'], 'sess-1');
    expect(discRepo.calls[1]['cursor'], 'cur-page-2');
    // Duplicate id=2 dropped; order preserved.
    expect(container.read(productsListingProvider).items.map((e) => e.productId), ['1', '2', '3', '4', '5']);
    expect(container.read(productsListingProvider).hasMore, isFalse);
  });

  test('Disabled flag and 503 server response fall back cleanly to legacy API', () async {
    final discRepo = _FakeDiscoveryRepo()..returnDisabled = true;
    final legacyRepo = _FakeLegacyRepo();

    // Case A: local flag disabled
    final offContainer = ProviderContainer(
      overrides: [
        discoveryEnabledProvider.overrideWithValue(false),
        discoveryProductsRepositoryProvider.overrideWithValue(discRepo),
        productsRepositoryProvider.overrideWithValue(legacyRepo),
      ],
    );
    addTearDown(offContainer.dispose);
    await offContainer.read(productsListingProvider.notifier).refreshList();
    expect(discRepo.calls, isEmpty);
    expect(legacyRepo.getProductsWithFacetsCalls, 1);

    // Case B: local flag on, server returns 503 disabled
    final fallbackContainer = ProviderContainer(
      overrides: [
        discoveryEnabledProvider.overrideWithValue(true),
        discoveryProductsRepositoryProvider.overrideWithValue(discRepo),
        productsRepositoryProvider.overrideWithValue(legacyRepo),
      ],
    );
    addTearDown(fallbackContainer.dispose);
    await fallbackContainer.read(productsListingProvider.notifier).refreshList();
    expect(discRepo.calls.length, 1);
    expect(legacyRepo.getProductsWithFacetsCalls, 2);
    expect(fallbackContainer.read(productsListingProvider).items.map((e) => e.productId), ['101', '102']);
    expect(fallbackContainer.read(productsListingProvider.notifier).isUsingDiscovery, isFalse);
  });

  test('Account change, filter change, and opt-out reset discovery session', () async {
    final discRepo = _FakeDiscoveryRepo();
    final legacyRepo = _FakeLegacyRepo();
    final authNotifier = _MutableAuthNotifier(
      const AuthSessionState(
        status: AuthSessionStatus.authenticated,
        customer: CustomerModel(id: 10, fullName: 'User 10'),
      ),
    );
    final privacyNotifier = _MutablePrivacyNotifier();

    final container = ProviderContainer(
      overrides: [
        discoveryEnabledProvider.overrideWithValue(true),
        discoveryProductsRepositoryProvider.overrideWithValue(discRepo),
        productsRepositoryProvider.overrideWithValue(legacyRepo),
        authSessionProvider.overrideWith(() => authNotifier),
        discoveryPrivacyProvider.overrideWith(() => privacyNotifier),
      ],
    );
    addTearDown(container.dispose);

    final notifier = container.read(productsListingProvider.notifier);
    await notifier.refreshList();
    expect(discRepo.calls.length, 1);
    final firstSess = notifier.discoverySessionId;

    // Account switch resets session & triggers refresh.
    authNotifier.switchCustomer(20);
    await Future<void>.delayed(Duration.zero);
    expect(discRepo.calls.length, 2);
    expect(notifier.discoverySessionId, isNot(equals(firstSess)));

    // Unsupported price filter falls back cleanly to legacy.
    notifier.setFilter(
      const AppFilterResult(priceRange: RangeValues(10, 50)),
    );
    await Future<void>.delayed(Duration.zero);
    expect(legacyRepo.getProductsWithFacetsCalls, 1);
    expect(notifier.isUsingDiscovery, isFalse);

    // Clear filter + opt-out forces legacy even while discoveryEnabled=true.
    notifier.clearFilters();
    await Future<void>.delayed(Duration.zero);
    privacyNotifier.setLocalOptOut(true);
    await Future<void>.delayed(Duration.zero);
    expect(notifier.isUsingDiscovery, isFalse);
  });

  test('DiscoveryEventFlusher sends buffered batches and pauses on server 503 disabled', () async {
    final queue = DiscoveryEventBatchQueue(enabled: true);
    final sentBatches = <Map<String, dynamic>>[];

    final flusher = DiscoveryEventFlusher(
      queue: queue,
      sendBatch: (path, body) async {
        sentBatches.add(body);
        return Response(
          requestOptions: RequestOptions(path: path),
          statusCode: 202,
          data: {'status': 'accepted'},
        );
      },
    );
    addTearDown(flusher.dispose);

    expect(
      queue.enqueue(
        productId: 7,
        type: DiscoveryClientEventType.impression,
        dedupSessionKey: 'sess-1',
      ),
      isTrue,
    );
    final flushed = await flusher.flushNow();
    expect(flushed, isTrue);
    expect(sentBatches.length, 1);
    expect(queue.bufferedEventCount, 0);

    // Server 503 disabled pauses further flushes.
    final pausedFlusher = DiscoveryEventFlusher(
      queue: queue,
      sendBatch: (path, body) async => Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 503,
        data: {'status': 'disabled'},
      ),
    );
    addTearDown(pausedFlusher.dispose);

    queue.enqueue(productId: 8, type: DiscoveryClientEventType.impression);
    final ok = await pausedFlusher.flushNow();
    expect(ok, isFalse);
    expect(pausedFlusher.isServerDisabled, isTrue);
  });

  testWidgets('ListingImpressionTracker requires 50% visible for 1 continuous second', (tester) async {
    final seen = <int>[];
    final controller = ScrollController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox(
            width: 400,
            height: 300,
            child: ListView.builder(
              controller: controller,
              itemExtent: 150,
              scrollCacheExtent: const ScrollCacheExtent.pixels(600), // Forces offscreen widgets to be built!
              itemCount: 10,
              itemBuilder: (_, index) {
                return ListingImpressionTracker(
                  trackingKey: 'sess:$index',
                  onVisible: () => seen.add(index),
                  child: SizedBox(height: 150, child: Text('Card $index')),
                );
              },
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    // Passing briefly (< 1s) must NOT fire!
    await tester.pump(const Duration(milliseconds: 500));
    expect(seen, isEmpty);

    // Remaining 600ms keeps 0 and 1 continuously visible for >= 1s.
    await tester.pump(const Duration(milliseconds: 600));
    expect(seen, [0, 1]);

    // Quick scroll past indices 2 and 3 (< 1s) must NOT fire them.
    controller.jumpTo(300);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    controller.jumpTo(600);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1100));
    expect(seen, [0, 1, 4, 5]);

    // Scroll back up to top: indices 0 and 1 MUST NOT duplicate.
    controller.jumpTo(0);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1100));
    expect(seen, [0, 1, 4, 5]);
  });

  test('EngagedViewTimer pauses in background and fires once after active time', () async {
    var fires = 0;

    final timer = EngagedViewTimer(
      threshold: const Duration(milliseconds: 200),
      onEngaged: () => fires++,
    );
    addTearDown(timer.dispose);

    // Inactive/backgrounded: must never fire.
    timer.setActive(false);
    await Future<void>.delayed(const Duration(milliseconds: 250));
    expect(fires, 0);

    // Active for 80ms, then backgrounded before threshold.
    timer.setActive(true);
    await Future<void>.delayed(const Duration(milliseconds: 80));
    timer.setActive(false);
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(fires, 0);

    // Resumed for remaining active time -> fires once.
    timer.setActive(true);
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(fires, 1);
    expect(timer.hasFired, isTrue);
  });

  test('Remote Config defaults safely to false and reads discovery keys accurately', () {
    final missing = AppRemoteConfig.fromMap(const {});
    expect(missing.productDiscoveryEnabled, isFalse);
    expect(missing.productDiscoveryTelemetryEnabled, isFalse);
    expect(missing.toDefaultsMap()[RemoteConfigKeys.productDiscoveryEnabled], isFalse);
    expect(missing.toDefaultsMap()[RemoteConfigKeys.productDiscoveryTelemetryEnabled], isFalse);

    final enabled = AppRemoteConfig.fromMap(const {
      RemoteConfigKeys.productDiscoveryEnabled: true,
      RemoteConfigKeys.productDiscoveryTelemetryEnabled: true,
    });
    expect(enabled.productDiscoveryEnabled, isTrue);
    expect(enabled.productDiscoveryTelemetryEnabled, isTrue);
  });

  test('Server 503 disabled prevents discovery retry loops until identity change', () async {
    final discRepo = _FakeDiscoveryRepo()..returnDisabled = true;
    final legacyRepo = _FakeLegacyRepo();
    final authNotifier = _MutableAuthNotifier(
      const AuthSessionState(
        status: AuthSessionStatus.authenticated,
        customer: CustomerModel(id: 1, fullName: 'Non-Canary'),
      ),
    );

    final container = ProviderContainer(
      overrides: [
        discoveryEnabledProvider.overrideWithValue(true),
        discoveryProductsRepositoryProvider.overrideWithValue(discRepo),
        productsRepositoryProvider.overrideWithValue(legacyRepo),
        authSessionProvider.overrideWith(() => authNotifier),
      ],
    );
    addTearDown(container.dispose);

    final notifier = container.read(productsListingProvider.notifier);
    await notifier.refreshList();
    expect(discRepo.calls.length, 1);
    expect(legacyRepo.getProductsWithFacetsCalls, 1);

    // Subsequent refresh MUST NOT retry discovery in a loop while same user is refused.
    await notifier.refreshList();
    expect(discRepo.calls.length, 1);
    expect(legacyRepo.getProductsWithFacetsCalls, 2);

    // Switching to another customer clears the refusal and checks server once.
    authNotifier.switchCustomer(2);
    await Future<void>.delayed(Duration.zero);
    expect(discRepo.calls.length, 2);
  });

  test('Phase 11D: debounced strong-signal flush batches multiple actions into one POST and pauses on network/503', () async {
    final queue = DiscoveryEventBatchQueue(enabled: true);
    final sentBatches = <Map<String, dynamic>>[];

    final flusher = DiscoveryEventFlusher(
      queue: queue,
      strongSignalDebounce: const Duration(milliseconds: 120),
      flushInterval: const Duration(seconds: 45),
      sendBatch: (path, body) async {
        sentBatches.add(body);
        return Response(
          requestOptions: RequestOptions(path: path),
          statusCode: 202,
          data: {'status': 'accepted'},
        );
      },
    );
    addTearDown(flusher.dispose);

    // Passive impression alone does NOT start early debounce flush.
    queue.enqueue(productId: 1, type: DiscoveryClientEventType.impression);
    flusher.onEventEnqueued(isStrongSignal: false);
    expect(flusher.hasPendingDebounce, isFalse);

    // Two rapid strong signals + one passive view MUST coalesce into a SINGLE HTTP POST!
    queue.enqueue(productId: 2, type: DiscoveryClientEventType.viewed);
    flusher.onEventEnqueued(isStrongSignal: false);
    queue.enqueue(productId: 2, type: DiscoveryClientEventType.engagedView);
    flusher.onEventEnqueued(isStrongSignal: true);
    expect(flusher.hasPendingDebounce, isTrue);

    await Future<void>.delayed(const Duration(milliseconds: 40));
    queue.enqueue(productId: 2, type: DiscoveryClientEventType.addedToCart);
    flusher.onEventEnqueued(isStrongSignal: true);

    await Future<void>.delayed(const Duration(milliseconds: 220));
    expect(sentBatches.length, 1);
    expect((sentBatches.first['events'] as List).length, 4);
    expect(queue.bufferedEventCount, 0);

    // Backgrounding cancels pending debounce cleanly.
    queue.enqueue(productId: 3, type: DiscoveryClientEventType.addedToCart);
    flusher.onEventEnqueued(isStrongSignal: true);
    expect(flusher.hasPendingDebounce, isTrue);
    flusher.setAppInForeground(false);
    expect(flusher.hasPendingDebounce, isFalse);
  });

  test('Phase 11D: pull-to-refresh sends refresh=1, handles 410 expiry cleanly, and toggles opt-out/opt-in', () async {
    final discRepo = _FakeDiscoveryRepo();
    final legacyRepo = _FakeLegacyRepo();
    final privacyNotifier = _MutablePrivacyNotifier();
    final queue = DiscoveryEventBatchQueue(enabled: true);
    var flushCalls = 0;

    final container = ProviderContainer(
      overrides: [
        discoveryEnabledProvider.overrideWithValue(true),
        discoveryProductsRepositoryProvider.overrideWithValue(discRepo),
        productsRepositoryProvider.overrideWithValue(legacyRepo),
        discoveryPrivacyProvider.overrideWith(() => privacyNotifier),
        discoveryEventQueueProvider.overrideWithValue(queue),
        discoveryEventFlusherProvider.overrideWithValue(
          DiscoveryEventFlusher(
            queue: queue,
            sendBatch: (path, body) async {
              flushCalls++;
              return Response(
                requestOptions: RequestOptions(path: path),
                statusCode: 202,
                data: {'status': 'accepted'},
              );
            },
          ),
        ),
      ],
    );
    addTearDown(container.dispose);

    final notifier = container.read(productsListingProvider.notifier);
    // Initial load uses refresh=false (allows early server snapshot reuse).
    await notifier.refreshList();
    expect(discRepo.calls.last['refresh'], isFalse);

    // Simulate returning from product details with a buffered strong signal, then pull-to-refresh.
    queue.enqueue(productId: 9, type: DiscoveryClientEventType.engagedView);
    await notifier.refreshList(forceRefresh: true);
    expect(discRepo.calls.last['refresh'], isTrue);
    expect(flushCalls, 1);

    // 410 Gone on cursor resets cleanly and refreshes without mixing sessions.
    discRepo.returnExpiredOnCursor = true;
    await notifier.loadMore();
    await Future<void>.delayed(Duration.zero);
    expect(discRepo.calls.last['cursor'], isNull);

    // 404 Not Found on stale cursor also resets cleanly without retry loop.
    discRepo.returnExpiredOnCursor = false;
    discRepo.returnNotFoundOnCursor = true;
    final callsBefore404 = discRepo.calls.length;
    await notifier.loadMore();
    await Future<void>.delayed(Duration.zero);
    expect(discRepo.calls.length, callsBefore404 + 2);
    expect(discRepo.calls.last['cursor'], isNull);

    // Opt-out disables discovery; opt-in re-enables cleanly on fresh session.
    privacyNotifier.setLocalOptOut(true);
    await Future<void>.delayed(Duration.zero);
    expect(notifier.isUsingDiscovery, isFalse);

    discRepo.returnNotFoundOnCursor = false;
    privacyNotifier.setLocalOptOut(false);
    await Future<void>.delayed(Duration.zero);
    expect(notifier.isUsingDiscovery, isTrue);
  });

  test('default recommended sort uses Discovery API, newest uses legacy API, and returning to recommended re-enables Discovery', () async {
    final discRepo = _FakeDiscoveryRepo();
    final legacyRepo = _FakeLegacyRepo();

    final container = ProviderContainer(
      overrides: [
        discoveryEnabledProvider.overrideWithValue(true),
        discoveryProductsRepositoryProvider.overrideWithValue(discRepo),
        productsRepositoryProvider.overrideWithValue(legacyRepo),
      ],
    );
    addTearDown(container.dispose);

    // Label check for Arabic UI
    expect(ListingControlsBar.sortLabel(ListingSort.relevance), 'مقترحة لك');

    final notifier = container.read(productsListingProvider.notifier);

    // 1) Initial generic listing defaults to ListingSort.relevance and calls Discovery API.
    notifier.initFromArgs({'source': 'generic'});
    await Future<void>.delayed(Duration.zero);
    expect(container.read(productsListingProvider).sort, ListingSort.relevance);
    expect(notifier.isUsingDiscovery, isTrue);
    expect(discRepo.calls.length, 1);
    expect(legacyRepo.getProductsWithFacetsCalls, 0);

    // 2) Selecting "الأحدث" (ListingSort.newest) switches cleanly to the legacy API.
    notifier.setSort(ListingSort.newest);
    await Future<void>.delayed(Duration.zero);
    expect(container.read(productsListingProvider).sort, ListingSort.newest);
    expect(notifier.isUsingDiscovery, isFalse);
    expect(legacyRepo.getProductsWithFacetsCalls, 1);
    expect(discRepo.calls.length, 1);

    // 3) Returning to "مقترحة لك" (ListingSort.relevance) re-enables Discovery API cleanly.
    notifier.setSort(ListingSort.relevance);
    await Future<void>.delayed(Duration.zero);
    expect(container.read(productsListingProvider).sort, ListingSort.relevance);
    expect(notifier.isUsingDiscovery, isTrue);
    expect(discRepo.calls.length, 2);
    expect(legacyRepo.getProductsWithFacetsCalls, 1);
  });

  test('DiscoveryEventFlusher pauses cleanly on ApiException 503 disabled instead of retrying', () async {
    final queue = DiscoveryEventBatchQueue(enabled: true);
    var attempts = 0;
    final flusher = DiscoveryEventFlusher(
      queue: queue,
      sendBatch: (path, body) async {
        attempts++;
        throw const ServerException(
          statusCode: 503,
          rawResponse: {'status': 'disabled'},
        );
      },
    );

    queue.enqueue(productId: 133, type: DiscoveryClientEventType.viewed);
    final sent = await flusher.flushNow();

    expect(sent, isFalse);
    expect(attempts, 1);
    expect(flusher.isServerDisabled, isTrue);

    // Subsequent flushes MUST be ignored (no infinite retry loop).
    final sentAgain = await flusher.flushNow();
    expect(sentAgain, isFalse);
    expect(attempts, 1);
  });

  test('DiscoveryProductsRepositoryImpl maps ApiException 503 disabled to fallback status', () async {
    final repo = DiscoveryProductsRepositoryImpl(
      apiClient: _ThrowingApiClient(
        const ServerException(
          statusCode: 503,
          rawResponse: {'status': 'disabled'},
        ),
      ),
    );

    final result = await repo.discover(limit: 10);
    expect(result.status, DiscoveryPageStatus.disabled);
    expect(result.isOk, isFalse);
  });

  test('Inline legacy fallback renders products in ONE request and disables telemetry app-wide', () async {
    final discRepo = _InlineLegacyFallbackRepo();
    final legacyRepo = _FakeLegacyRepo();

    final container = ProviderContainer(
      overrides: [
        discoveryEnabledProvider.overrideWithValue(true),
        discoveryTelemetryEnabledProvider.overrideWithValue(true),
        discoveryProductsRepositoryProvider.overrideWithValue(discRepo),
        productsRepositoryProvider.overrideWithValue(legacyRepo),
      ],
    );
    addTearDown(container.dispose);

    final notifier = container.read(productsListingProvider.notifier);
    notifier.initFromArgs({'source': 'generic'});
    await Future<void>.delayed(Duration.zero);

    final state = container.read(productsListingProvider);
    expect(state.items.map((e) => e.id).toList(), ['101', '102']);
    expect(state.totalCount, 12);
    expect(state.hasMore, isTrue);
    expect(notifier.isUsingDiscovery, isFalse);
    // ZERO wasted second HTTP request!
    expect(discRepo.calls, 1);
    expect(legacyRepo.getProductsWithFacetsCalls, 0);
    // App-wide cohort flag & telemetry queue are disabled immediately!
    expect(container.read(serverDiscoveryAccessProvider), isFalse);
    expect(container.read(discoveryEventQueueProvider).enabled, isFalse);

    // Subsequent refresh skips /discover entirely and goes straight to legacy API.
    await notifier.refreshList();
    expect(discRepo.calls, 1);
    expect(legacyRepo.getProductsWithFacetsCalls, 1);
  });
}

class _InlineLegacyFallbackRepo implements IDiscoveryProductsRepository {
  int calls = 0;

  @override
  Future<DiscoveryPageResult> discover({
    int limit = 10,
    String? categoryId,
    int? brandId,
    bool? inStock,
    bool? hasDiscount,
    double? minDiscount,
    String? discoverySessionId,
    String? cursor,
    bool refresh = false,
    CancelToken? cancelToken,
  }) async {
    calls++;
    return DiscoveryPageResult(
      status: DiscoveryPageStatus.ok,
      items: [_item(101), _item(102)],
      discoveryEnabled: false,
      telemetryEnabled: false,
      fallbackMode: 'legacy',
      currentPage: 1,
      lastPage: 2,
      totalCount: 12,
      hasMore: true,
    );
  }
}

class _ThrowingApiClient extends ApiClient {
  _ThrowingApiClient(this._error) : super(baseUrl: 'https://example.invalid');

  final Object _error;

  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
    ProgressCallback? onReceiveProgress,
  }) async {
    throw _error;
  }
}

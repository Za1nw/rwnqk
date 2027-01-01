import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/constants/app_env.dart';
import 'package:rwnaqk_frontend/core/di/core_providers.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/routing/app_nav.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/utils/app_filter_utils.dart';
import 'package:rwnaqk_frontend/core/utils/app_product_utils.dart';
import 'package:rwnaqk_frontend/core/widgets/dialogs/cart_added_dialog.dart';
import 'package:rwnaqk_frontend/core/widgets/dialogs/favorite_added_dialog.dart';
import 'package:rwnaqk_frontend/core/widgets/dialogs/guest_auth_prompt_dialog.dart';
import 'package:rwnaqk_frontend/core/widgets/feedback/app_toast.dart';
import 'package:rwnaqk_frontend/modules/cart/providers/cart_providers.dart';
import 'package:rwnaqk_frontend/modules/catalog/controllers/flash_sale_service.dart';
import 'package:rwnaqk_frontend/modules/catalog/controllers/product_details_service.dart';
import 'package:rwnaqk_frontend/modules/catalog/controllers/products_listing_service.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/filter_facets_model.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/product_attribute_group.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/discovery_event_batch_queue.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/discovery_products_repository.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/discovery_session_state.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/product_review.dart';
import 'package:rwnaqk_frontend/modules/catalog/providers/discovery_providers.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/products_models.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/repositories/products_repository.dart';
import 'package:rwnaqk_frontend/modules/catalog/models/product_details_state.dart';
import 'package:rwnaqk_frontend/modules/catalog/models/products_listing_state.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/app_filter_sheet.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_category_item.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_product_item.dart';
import 'package:rwnaqk_frontend/modules/home/providers/home_providers.dart';
import 'package:rwnaqk_frontend/modules/wishlist/models/wishlist_state.dart';
import 'package:rwnaqk_frontend/modules/wishlist/providers/wishlist_providers.dart';
import 'package:rwnaqk_frontend/routes/app_routes.dart';
import 'package:share_plus/share_plus.dart';

/// مزود خدمة منطق المنتجات النقي [ProductsListingService]
final productsListingServiceProvider = Provider<ProductsListingService>((ref) {
  return ProductsListingService();
});

/// مزود خدمة تفاصيل المنتج [ProductDetailsService]
final productDetailsServiceProvider = Provider<ProductDetailsService>((ref) {
  return ProductDetailsService();
});

/// موفر قائمة الفئات [categoriesProvider]
final categoriesProvider = FutureProvider<List<HomeCategoryItem>>((ref) async {
  final repo = ref.watch(productsRepositoryProvider);
  return repo.getCategories();
});

/// موفر الأبناء المباشرين لفئة محددة في شاشة المنتجات بالاعتماد على الكاش [listingSubcategoriesProvider]
final listingSubcategoriesProvider = FutureProvider.autoDispose
    .family<List<CategoryFacetItem>, int>((ref, parentId) async {
      final repo = ref.watch(productsRepositoryProvider);
      return AppFilterUtils.loadCategoryLevel(repo, parentId);
    });

/// موفر التصنيفات الرئيسية لشريط التصفح السريع في شاشة المنتجات [listingRootCategoriesProvider]
final listingRootCategoriesProvider =
    FutureProvider.autoDispose<List<CategoryFacetItem>>((ref) async {
      final repo = ref.watch(productsRepositoryProvider);
      final cats = await repo.getCategories(parentId: 'null');
      final list = cats.isEmpty ? await repo.getCategories() : cats;
      return list
          .map(
            (c) => CategoryFacetItem(
              id: int.tryParse(c.id) ?? 0,
              name: c.name,
              parentId: c.parentId != null ? int.tryParse(c.parentId!) : null,
              docCount: c.count,
              hasChildren: c.hasChildren,
            ),
          )
          .where((c) => c.id > 0)
          .toList();
    });

/// موفر حالة قائمة المنتجات والكتالوج [productsListingProvider]
final productsListingProvider =
    NotifierProvider<ProductsListingNotifier, ProductsListingState>(
      ProductsListingNotifier.new,
    );

/// موفر مستقل لحالة تبويب «منتجاتنا» في شريط التنقل السفلي لمنع تداخل حالته مع الشاشات الفرعية
final tabProductsListingProvider =
    NotifierProvider<ProductsListingNotifier, ProductsListingState>(
      ProductsListingNotifier.new,
    );

/// موفر معزول لكل شاشة منتجات فرعية مكدسة في الملاح لمنع تداخل حالتها عند الرجوع
final productsListingFamily = NotifierProvider.autoDispose
    .family<ProductsListingNotifier, ProductsListingState, int>(
      (_) => ProductsListingNotifier(),
    );

/// متحكم حالة قائمة المنتجات المعتمد على Riverpod 3
class ProductsListingNotifier extends Notifier<ProductsListingState> {
  IProductsRepository get _repo => ref.read(productsRepositoryProvider);
  IDiscoveryProductsRepository get _discoveryRepo =>
      ref.read(discoveryProductsRepositoryProvider);
  ProductsListingService get _service =>
      ref.read(productsListingServiceProvider);

  int _requestSeq = 0;
  CancelToken? _activeCancelToken;
  CancelToken? _loadMoreCancelToken;
  bool _hasExplicitSort = false;
  bool _usingDiscovery = false;
  DiscoverySessionState _discoverySession = const DiscoverySessionState();

  /// Active impression dedup scope key (session-scoped in discovery mode).
  String get impressionScopeKey =>
      _usingDiscovery && _discoverySession.sessionId != null
      ? 'disc:${_discoverySession.sessionId}'
      : 'list:${state.source}:${state.categoryId ?? 'all'}';

  /// Whether the current listing request is backed by Discovery API.
  bool get isUsingDiscovery => _usingDiscovery;

  /// Active discovery session ID (null in legacy pagination mode).
  String? get discoverySessionId => _discoverySession.sessionId;

  @override
  ProductsListingState build() {
    ref.onDispose(() {
      _activeCancelToken?.cancel('ProductsListingNotifier disposed');
      _activeCancelToken = null;
      _loadMoreCancelToken?.cancel('ProductsListingNotifier disposed');
      _loadMoreCancelToken = null;
    });

    // Reset discovery session & reload if authenticated customer changes.
    ref.listen(authSessionProvider, (previous, next) {
      if (previous?.customerId != next.customerId) {
        ref.read(serverDiscoveryAccessProvider.notifier).reset();
        if (_usingDiscovery || ref.read(discoveryEnabledProvider)) {
          _resetDiscoverySession();
          ref.read(discoverySessionProvider.notifier).reset();
          if (state.items.isNotEmpty || state.isLoading) {
            unawaited(refreshList(showSkeleton: true));
          }
        }
      }
    });

    // Reset discovery state cleanly whenever Remote Config toggles off/on.
    ref.listen<bool>(discoveryEnabledProvider, (prev, next) {
      if (prev != next) {
        ref.read(serverDiscoveryAccessProvider.notifier).reset();
        _resetDiscoverySession();
        ref.read(discoverySessionProvider.notifier).reset();
        if (state.items.isNotEmpty || state.isLoading) {
          unawaited(refreshList(showSkeleton: true));
        }
      }
    });

    // Reset discovery session & reload immediately when personalization opt-out toggles.
    ref.listen<DiscoveryPrivacyState>(discoveryPrivacyProvider, (prev, next) {
      if (prev?.isOptedOut != next.isOptedOut &&
          (_usingDiscovery || ref.read(discoveryEnabledProvider))) {
        _resetDiscoverySession();
        ref.read(discoverySessionProvider.notifier).reset();
        if (state.items.isNotEmpty || state.isLoading) {
          unawaited(refreshList(showSkeleton: true));
        }
      }
    });

    return ProductsListingState.initial();
  }

  void _resetDiscoverySession() {
    _usingDiscovery = false;
    _discoverySession = _discoverySession.beginFreshSession();
  }

  bool _shouldUseDiscovery() {
    if (!ref.read(serverDiscoveryAccessProvider)) return false;
    if (!ref.read(discoveryEnabledProvider)) return false;
    if (ref.read(discoveryPrivacyProvider).isOptedOut) return false;
    if (_hasExplicitSort) return false;
    if (state.searchQuery != null && state.searchQuery!.trim().isNotEmpty) {
      return false;
    }
    if (state.isFlashSale == true) return false;
    if (state.source == 'most_popular' ||
        state.source == 'top_products' ||
        state.source == 'flash_sale' ||
        state.source == 'new_items' ||
        state.source == 'search') {
      return false;
    }
    if (state.selectedLeafCategoryIds.length > 1) return false;
    final filter = state.filterResult;
    if (filter != null) {
      if (filter.selectedBrandIds.length > 1) return false;
      if (filter.selectedAttributes.isNotEmpty) return false;
      if (filter.discountOnly == true) return false;
      if (filter.priceRange.start > 0 || filter.priceRange.end > 0) {
        return false;
      }
    }
    return true;
  }

  /// Record a viewport-verified product impression (deduped per session).
  void recordImpression(HomeProductItem item) {
    final pid = int.tryParse(item.productId);
    if (pid == null || pid <= 0) return;

    final queue = ref.read(discoveryEventQueueProvider);
    final flusher = ref.read(discoveryEventFlusherProvider);
    if (queue.enqueue(
      productId: pid,
      type: DiscoveryClientEventType.impression,
      dedupSessionKey: impressionScopeKey,
    )) {
      flusher.onEventEnqueued();
    }
  }

  /// تهيئة القائمة من المعاملات القادمة من المسار أو الشاشات السابقة
  void initFromArgs(dynamic args) {
    final map = args is Map ? args : const {};
    final t = map['title'];
    final s = map['source'];
    final raw = map['items'];
    final catId =
        map['categoryId']?.toString() ??
        (s is String && s.startsWith('category_')
            ? s.replaceFirst('category_', '')
            : null);
    final brandId = map['brandId'] is int
        ? map['brandId'] as int
        : (map['brandId'] != null
              ? int.tryParse(map['brandId'].toString())
              : null);
    final search = map['search']?.toString() ?? map['query']?.toString();
    final isFlash = map['isFlashSale'] == true || s == 'flash_sale';
    final resolvedSource = (s is String && s.trim().isNotEmpty)
        ? s.trim()
        : (catId != null
              ? 'category_$catId'
              : (search != null && search.trim().isNotEmpty
                    ? 'search'
                    : (isFlash ? 'flash_sale' : 'generic')));
    final resolvedTitle = (t is String && t.trim().isNotEmpty)
        ? t.trim()
        : _defaultTitleForSource(resolvedSource);

    String? cleanArg(dynamic rawVal) {
      if (rawVal == null) return null;
      final str = rawVal.toString().trim();
      return str.isEmpty ? null : str;
    }

    final subtitle = cleanArg(map['subtitle']);
    final badge = cleanArg(map['badge']);
    final bannerImageUrl = cleanArg(map['bannerImageUrl']);
    final bannerId = cleanArg(map['bannerId']);

    final initialList = _service.resolveItems(raw);
    final isNewContext =
        catId != state.categoryId ||
        brandId != state.brandId ||
        search != state.searchQuery ||
        (isFlash ? true : null) != state.isFlashSale ||
        resolvedSource != state.source ||
        bannerId != state.bannerId;
    final discoveryAllowedForSource =
        ref.read(discoveryEnabledProvider) &&
        !ref.read(discoveryPrivacyProvider).isOptedOut &&
        (search == null || search.trim().isEmpty) &&
        !isFlash &&
        resolvedSource != 'most_popular' &&
        resolvedSource != 'top_products' &&
        resolvedSource != 'flash_sale' &&
        resolvedSource != 'new_items' &&
        resolvedSource != 'search';
    final defaultSort = switch (resolvedSource) {
      'most_popular' => ListingSort.popular,
      'top_products' => ListingSort.rating,
      'flash_sale' => ListingSort.discountHigh,
      _ =>
        discoveryAllowedForSource ? ListingSort.relevance : ListingSort.newest,
    };
    if (isNewContext) {
      _hasExplicitSort = false;
      _resetDiscoverySession();
    }
    state = state.copyWith(
      title: resolvedTitle,
      source: resolvedSource,
      contextSubtitle: () => subtitle,
      contextBadge: () => badge,
      contextBannerImageUrl: () => bannerImageUrl,
      bannerId: () => bannerId,
      initialItems: const [],
      items: initialList,
      page: 1,
      hasMore: true,
      sort: isNewContext ? defaultSort : state.sort,
      categoryId: () => catId,
      brandId: () => brandId,
      searchQuery: () => search,
      isFlashSale: () => isFlash ? true : null,
      filterResult: isNewContext ? () => null : null,
      activeFilterCount: isNewContext ? 0 : state.activeFilterCount,
      facets: isNewContext ? () => null : null,
      totalCount: isNewContext
          ? () => (initialList.isNotEmpty ? initialList.length : null)
          : null,
      categoryPath: isNewContext ? const [] : state.categoryPath,
      selectedLeafCategoryIds: isNewContext
          ? const <int>{}
          : state.selectedLeafCategoryIds,
      initialCategoryId: () => catId,
      initialTitle: resolvedTitle,
      initialSource: resolvedSource,
      errorMessage: () => null,
    );

    refreshList();
  }

  static String _defaultTitleForSource(String source) {
    switch (source) {
      case 'new_items':
        return 'وصل حديثاً';
      case 'most_popular':
        return 'الأكثر شعبية';
      case 'top_products':
        return 'أفضل المنتجات';
      case 'just_for_you':
        return 'مختارة لك';
      case 'flash_sale':
        return 'عروض سريعة';
      case 'banner_offer':
        return 'منتجات العرض';
      case 'search':
        return 'نتائج البحث';
      case 'categories':
        return 'التصنيفات';
      default:
        return 'المنتجات';
    }
  }

  /// تحديث القائمة من البداية (Pull to refresh / Filter change)
  Future<void> refreshList({
    bool forceRefresh = false,
    bool showSkeleton = false,
  }) async {
    if (!ref.mounted) return;
    _activeCancelToken?.cancel('Superseded by newer listing request');
    _loadMoreCancelToken?.cancel('Superseded by newer listing request');
    final token = CancelToken();
    _activeCancelToken = token;
    final seq = ++_requestSeq;

    state = state.copyWith(
      isLoading: state.items.isEmpty || forceRefresh || showSkeleton,
      isLoadingMore: false,
      errorMessage: () => null,
      page: 1,
      hasMore: true,
    );

    try {
      final double? minPrice = state.filterResult?.priceRange.start;
      final double? maxPrice = state.filterResult?.priceRange.end;
      final List<int>? categoryIds = state.selectedLeafCategoryIds.length > 1
          ? (state.selectedLeafCategoryIds.toList()..sort())
          : null;
      final categoryId = categoryIds == null ? state.categoryId : null;
      final brandIds = state.filterResult?.selectedBrandIds.isNotEmpty == true
          ? state.filterResult!.selectedBrandIds.toList()
          : (state.brandId != null ? [state.brandId!] : null);
      final attributes = state.filterResult?.selectedAttributes.map(
        (key, value) => MapEntry(key, value.toList()),
      );
      final inStock = state.filterResult?.inStockOnly == true ? true : null;
      final minDiscount = state.filterResult?.discountOnly == true ? 1.0 : null;

      // Opt-in Hybrid Product Discovery path (never mixed with legacy offset pages).
      if (_shouldUseDiscovery()) {
        final nextSession = _discoverySession.beginFreshSession();
        _discoverySession = nextSession;
        final discSeq = nextSession.requestSeq;
        ref.read(discoverySessionProvider.notifier).reset();

        if (forceRefresh) {
          // Non-blocking best-effort nudge so pending strong signals begin uploading in parallel.
          // Listing refresh NEVER waits for Queue processing.
          unawaited(ref.read(discoveryEventFlusherProvider).flushNow());
        }

        final discResult = await _discoveryRepo.discover(
          limit: 10,
          categoryId: categoryId,
          brandId: brandIds != null && brandIds.isNotEmpty
              ? brandIds.first
              : null,
          inStock: inStock,
          refresh: forceRefresh,
          cancelToken: token,
        );

        if (!ref.mounted || seq != _requestSeq) return;

        if (discResult.isLegacyFallback) {
          // Backend served legacy products inline in ONE 200 OK response:
          // disable discovery & telemetry app-wide for this actor and render immediately
          // (zero wasted second HTTP request, zero events sent).
          ref.read(serverDiscoveryAccessProvider.notifier).markDisabled();
          _resetDiscoverySession();
          ref.read(discoverySessionProvider.notifier).reset();

          if (kDebugMode) {
            debugPrint(
              '[Discovery] Inline legacy fallback items=${discResult.items.length} hasMore=${discResult.hasMore}',
            );
          }

          state = state.copyWith(
            initialItems: const [],
            items: discResult.items,
            totalCount: () => discResult.totalCount ?? discResult.items.length,
            isLoading: false,
            hasMore: discResult.hasMore,
            page: discResult.currentPage ?? 1,
          );
          return;
        }

        if (discResult.isOk &&
            discResult.discoverySessionId != null &&
            discResult.discoverySessionId!.isNotEmpty) {
          _usingDiscovery = true;
          _discoverySession = _discoverySession.applyFirstPage(
            responseSeq: discSeq,
            newSessionId: discResult.discoverySessionId!,
            pageProductIds: discResult.items
                .map((e) => int.tryParse(e.productId) ?? 0)
                .where((id) => id > 0)
                .toList(),
            newNextCursor: discResult.nextCursor,
            newHasMore: discResult.hasMore,
          );
          ref
              .read(discoverySessionProvider.notifier)
              .applyFirstPage(
                responseSeq: ref.read(discoverySessionProvider).requestSeq,
                sessionId: discResult.discoverySessionId!,
                productIds: _discoverySession.productIds,
                nextCursor: discResult.nextCursor,
                hasMore: discResult.hasMore,
              );

          final seen = <String>{};
          final deduped = <HomeProductItem>[];
          for (final item in discResult.items) {
            if (seen.add(item.productId)) {
              deduped.add(item);
            }
          }

          if (kDebugMode) {
            debugPrint(
              '[Discovery] OK session=${discResult.discoverySessionId} items=${deduped.length} hasMore=${discResult.hasMore} reused=${discResult.sessionReused} refresh=$forceRefresh rateLimited=${discResult.refreshRateLimited}',
            );
          }

          state = state.copyWith(
            initialItems: const [],
            items: deduped,
            totalCount: () => deduped.length,
            isLoading: false,
            hasMore: discResult.hasMore,
            page: 1,
          );
          return;
        }

        // Server disabled (503) or unavailable (e.g., outside Canary cohort) ->
        // remember server refusal until account/config changes to prevent retry loops.
        if (kDebugMode) {
          debugPrint(
            '[Discovery] Fallback to legacy API status=${discResult.status}',
          );
        }
        if (discResult.status == DiscoveryPageStatus.disabled) {
          ref.read(serverDiscoveryAccessProvider.notifier).markDisabled();
        }
        _resetDiscoverySession();
      } else {
        if (kDebugMode) {
          debugPrint(
            '[Discovery] Bypassed source=${state.source} sort=${state.sort.name} explicitSort=$_hasExplicitSort enabled=${ref.read(discoveryEnabledProvider)} serverAllowed=${ref.read(serverDiscoveryAccessProvider)}',
          );
        }
        _resetDiscoverySession();
      }

      final envelope = await _repo.getProductsWithFacets(
        page: 1,
        limit: 10,
        sort: state.sort,
        minPrice: minPrice,
        maxPrice: maxPrice,
        categoryId: categoryId,
        categoryIds: categoryIds,
        brandIds: brandIds,
        attributes: attributes,
        inStock: inStock,
        minDiscount: minDiscount,
        search: state.searchQuery,
        isFlashSale: state.isFlashSale,
        categoryFacetsMode: 'roots',
        forceRefresh: forceRefresh,
        skipFacets: false,
        cancelToken: token,
      );

      if (!ref.mounted || seq != _requestSeq) return;

      state = state.copyWith(
        initialItems: const [],
        items: envelope.items,
        totalCount: () => envelope.pagination.total > 0
            ? envelope.pagination.total
            : envelope.items.length,
        facets: () => envelope.facets ?? state.facets,
        isLoading: false,
        hasMore: envelope.pagination.currentPage < envelope.pagination.lastPage,
        page: 1,
      );
    } catch (e) {
      if (e is DioException && e.type == DioExceptionType.cancel) return;
      if (!ref.mounted || seq != _requestSeq) return;
      final hasItems = state.items.isNotEmpty;
      state = state.copyWith(
        isLoading: false,
        errorMessage: hasItems
            ? () => null
            : () => Tk.commonSomethingWentWrong.tr,
      );
      if (hasItems) {
        AppToast.error(Tk.commonSomethingWentWrong.tr);
      }
    }
  }

  /// تحميل المزيد من العناصر عند التمرير لنهاية القائمة مع منع التكرار
  Future<void> loadMore() async {
    if (!ref.mounted) return;
    if (state.isLoadingMore || !state.hasMore || state.isLoading) return;
    if (state.initialItems.isNotEmpty) return;

    final seq = _requestSeq;
    final token = CancelToken();
    _loadMoreCancelToken = token;
    state = state.copyWith(isLoadingMore: true);

    try {
      // Opt-in Discovery Cursor Pagination path.
      if (_usingDiscovery) {
        final loadingSession = _discoverySession.beginLoadMore();
        if (loadingSession == null) {
          state = state.copyWith(isLoadingMore: false, hasMore: false);
          return;
        }
        _discoverySession = loadingSession;
        final discSeq = loadingSession.requestSeq;
        final sessionId = loadingSession.sessionId!;
        final cursor = loadingSession.nextCursor!;
        final categoryId = state.categoryId;
        final brandIds = state.filterResult?.selectedBrandIds.isNotEmpty == true
            ? state.filterResult!.selectedBrandIds.toList()
            : (state.brandId != null ? [state.brandId!] : null);
        final inStock = state.filterResult?.inStockOnly == true ? true : null;

        final discResult = await _discoveryRepo.discover(
          limit: 10,
          categoryId: categoryId,
          brandId: brandIds != null && brandIds.isNotEmpty
              ? brandIds.first
              : null,
          inStock: inStock,
          discoverySessionId: sessionId,
          cursor: cursor,
          cancelToken: token,
        );

        if (!ref.mounted || seq != _requestSeq) return;

        if (discResult.status == DiscoveryPageStatus.sessionExpired ||
            discResult.status == DiscoveryPageStatus.sessionNotFound) {
          // Cleanly reset without mixing lists from mismatched sessions.
          _discoverySession = _discoverySession.handleSessionExpired();
          state = state.copyWith(isLoadingMore: false);
          unawaited(refreshList(showSkeleton: true));
          return;
        }

        if (discResult.status == DiscoveryPageStatus.disabled) {
          // Server disabled mid-scroll -> remember refusal app-wide, cleanly reset & fall back.
          ref.read(serverDiscoveryAccessProvider.notifier).markDisabled();
          _resetDiscoverySession();
          state = state.copyWith(isLoadingMore: false);
          unawaited(refreshList(showSkeleton: true));
          return;
        }

        if (!discResult.isOk) {
          _discoverySession = DiscoverySessionState(
            sessionId: _discoverySession.sessionId,
            nextCursor: _discoverySession.nextCursor,
            hasMore: _discoverySession.hasMore,
            isLoadingMore: false,
            requestSeq: _discoverySession.requestSeq,
            productIds: _discoverySession.productIds,
          );
          state = state.copyWith(isLoadingMore: false);
          return;
        }

        _discoverySession = _discoverySession.appendCursorPage(
          responseSeq: discSeq,
          responseSessionId: discResult.discoverySessionId ?? sessionId,
          pageProductIds: discResult.items
              .map((e) => int.tryParse(e.productId) ?? 0)
              .where((id) => id > 0)
              .toList(),
          newNextCursor: discResult.nextCursor,
          newHasMore: discResult.hasMore,
        );
        ref
            .read(discoverySessionProvider.notifier)
            .appendPage(
              responseSeq: ref.read(discoverySessionProvider).requestSeq,
              sessionId: discResult.discoverySessionId ?? sessionId,
              productIds: discResult.items
                  .map((e) => int.tryParse(e.productId) ?? 0)
                  .where((id) => id > 0)
                  .toList(),
              nextCursor: discResult.nextCursor,
              hasMore: discResult.hasMore,
            );

        final existingIds = state.items.map((e) => e.productId).toSet();
        final merged = List<HomeProductItem>.from(state.items);
        for (final item in discResult.items) {
          if (existingIds.add(item.productId)) {
            merged.add(item);
          }
        }

        state = state.copyWith(
          items: merged,
          totalCount: () => merged.length,
          isLoadingMore: false,
          hasMore: discResult.hasMore,
          page: state.page + 1,
        );
        return;
      }

      final nextPage = state.page + 1;
      final double? minPrice = state.filterResult?.priceRange.start;
      final double? maxPrice = state.filterResult?.priceRange.end;
      final List<int>? categoryIds = state.selectedLeafCategoryIds.length > 1
          ? (state.selectedLeafCategoryIds.toList()..sort())
          : null;
      final categoryId = categoryIds == null ? state.categoryId : null;
      final brandIds = state.filterResult?.selectedBrandIds.isNotEmpty == true
          ? state.filterResult!.selectedBrandIds.toList()
          : (state.brandId != null ? [state.brandId!] : null);
      final attributes = state.filterResult?.selectedAttributes.map(
        (key, value) => MapEntry(key, value.toList()),
      );
      final inStock = state.filterResult?.inStockOnly == true ? true : null;
      final minDiscount = state.filterResult?.discountOnly == true ? 1.0 : null;

      final envelope = await _repo.getProductsWithFacets(
        page: nextPage,
        limit: 10,
        sort: state.sort,
        minPrice: minPrice,
        maxPrice: maxPrice,
        categoryId: categoryId,
        categoryIds: categoryIds,
        brandIds: brandIds,
        attributes: attributes,
        inStock: inStock,
        minDiscount: minDiscount,
        search: state.searchQuery,
        isFlashSale: state.isFlashSale,
        skipFacets: true,
        cancelToken: token,
      );

      if (!ref.mounted || seq != _requestSeq) return;

      final more = envelope.items;
      if (more.isEmpty) {
        state = state.copyWith(isLoadingMore: false, hasMore: false);
      } else {
        state = state.copyWith(
          items: [...state.items, ...more],
          isLoadingMore: false,
          page: nextPage,
          hasMore:
              envelope.pagination.currentPage < envelope.pagination.lastPage,
        );
      }
    } catch (e) {
      // Obsolete requests must not touch disposed or newer listing state.
      if (!ref.mounted || seq != _requestSeq) return;
      if (_usingDiscovery) {
        _discoverySession = DiscoverySessionState(
          sessionId: _discoverySession.sessionId,
          nextCursor: _discoverySession.nextCursor,
          hasMore: _discoverySession.hasMore,
          requestSeq: _discoverySession.requestSeq,
          productIds: _discoverySession.productIds,
        );
      }
      state = state.copyWith(isLoadingMore: false);
      if (e is DioException && e.type == DioExceptionType.cancel) return;
      AppToast.error(Tk.commonSomethingWentWrong.tr);
    } finally {
      if (identical(_loadMoreCancelToken, token)) {
        _loadMoreCancelToken = null;
      }
    }
  }

  /// الانتقال إلى فئة فرعية مباشرة مع الحفاظ على سياق التصفح الحالي
  Future<void> selectCategory(String categoryId, {String? title}) async {
    if (state.categoryId == categoryId) return;
    state = state.copyWith(
      categoryId: () => categoryId,
      source: 'category_$categoryId',
      title: title ?? state.title,
      contextSubtitle: () => null,
      contextBadge: () => null,
      contextBannerImageUrl: () => null,
      bannerId: () => null,
      initialItems: const [],
      facets: () => null,
      totalCount: () => null,
    );
    await refreshList(showSkeleton: true);
  }

  /// التفاعل مع الضغط على فئة في الشريط الخارجي (تبديل الفئات الفرعية أو التصفية المباشرة للفئة النهائية)
  Future<void> onOuterCategoryTap(CategoryFacetItem category) async {
    var hasSubcategories = category.hasChildren == true;
    if (category.hasChildren == null) {
      final children = await AppFilterUtils.loadCategoryLevel(
        _repo,
        category.id,
      );
      hasSubcategories = children.isNotEmpty;
    }

    if (hasSubcategories) {
      final nextPath = [...state.categoryPath, category];
      state = state.copyWith(
        categoryPath: nextPath,
        selectedLeafCategoryIds: const <int>{},
        categoryId: () => category.id.toString(),
        source: state.initialSource == 'all'
            ? 'all'
            : 'category_${category.id}',
        title: category.name,
        filterResult: () => null,
        activeFilterCount: 0,
        initialItems: const [],
        facets: () => null,
        totalCount: () => null,
      );
      await refreshList(showSkeleton: true);
      return;
    }

    // فئة نهائية بدون أبناء: تبديل (تحديد / إلغاء تحديد) لإتاحة اختيار أكثر من فئة على نفس المستوى
    final nextSelected = Set<int>.from(state.selectedLeafCategoryIds);
    if (nextSelected.contains(category.id)) {
      nextSelected.remove(category.id);
    } else {
      nextSelected.add(category.id);
    }

    if (nextSelected.isEmpty) {
      await onOuterAllCategoriesTap();
      return;
    }

    final fallbackParent = state.categoryPath.isNotEmpty
        ? state.categoryPath.last
        : null;
    final String nextCategoryId = nextSelected.length == 1
        ? nextSelected.first.toString()
        : (fallbackParent?.id.toString() ??
              state.initialCategoryId ??
              nextSelected.first.toString());
    final String baseMultiTitle = fallbackParent?.name ?? state.initialTitle;
    final String nextTitle = nextSelected.length == 1
        ? category.name
        : '$baseMultiTitle (${nextSelected.length})';
    final String nextSource = state.initialSource == 'all'
        ? 'all'
        : (nextSelected.length == 1
              ? 'category_${nextSelected.first}'
              : state.initialSource);

    state = state.copyWith(
      selectedLeafCategoryIds: nextSelected,
      categoryId: () => nextCategoryId,
      source: nextSource,
      title: nextTitle,
      filterResult: () => null,
      activeFilterCount: 0,
      initialItems: const [],
      facets: () => null,
      totalCount: () => null,
    );
    await refreshList(showSkeleton: true);
  }

  /// الضغط على زر «الكل» في شريط الفئات الخارجي
  Future<void> onOuterAllCategoriesTap() async {
    if (state.selectedLeafCategoryIds.isEmpty && state.categoryPath.isEmpty) {
      return;
    }
    if (state.categoryPath.isEmpty) {
      state = state.copyWith(
        selectedLeafCategoryIds: const <int>{},
        categoryId: () => state.initialCategoryId,
        source: state.initialSource,
        title: state.initialTitle,
        filterResult: () => null,
        activeFilterCount: 0,
        initialItems: const [],
        facets: () => null,
        totalCount: () => null,
      );
      await refreshList(showSkeleton: true);
      return;
    }

    final parent = state.categoryPath.last;
    state = state.copyWith(
      selectedLeafCategoryIds: const <int>{},
      categoryId: () => parent.id.toString(),
      source: state.initialSource == 'all' ? 'all' : 'category_${parent.id}',
      title: parent.name,
      filterResult: () => null,
      activeFilterCount: 0,
      initialItems: const [],
      facets: () => null,
      totalCount: () => null,
    );
    await refreshList(showSkeleton: true);
  }

  /// الرجوع مستوى واحد للأعلى عند التصفح داخل فئة تحتوي على فئات فرعية
  Future<void> onOuterCategoryBack() async {
    if (state.categoryPath.isEmpty) return;
    final nextPath = state.categoryPath.sublist(
      0,
      state.categoryPath.length - 1,
    );
    if (nextPath.isEmpty) {
      state = state.copyWith(
        categoryPath: const [],
        selectedLeafCategoryIds: const <int>{},
        categoryId: () => state.initialCategoryId,
        source: state.initialSource,
        title: state.initialTitle,
        filterResult: () => null,
        activeFilterCount: 0,
        initialItems: const [],
        facets: () => null,
        totalCount: () => null,
      );
      await refreshList(showSkeleton: true);
      return;
    }

    final parent = nextPath.last;
    state = state.copyWith(
      categoryPath: nextPath,
      selectedLeafCategoryIds: const <int>{},
      categoryId: () => parent.id.toString(),
      source: state.initialSource == 'all' ? 'all' : 'category_${parent.id}',
      title: parent.name,
      filterResult: () => null,
      activeFilterCount: 0,
      initialItems: const [],
      facets: () => null,
      totalCount: () => null,
    );
    await refreshList(showSkeleton: true);
  }

  /// تغيير ترتيب العناصر
  void setSort(ListingSort sort) {
    final wantsDiscovery =
        sort == ListingSort.relevance &&
        ref.read(discoveryEnabledProvider) &&
        !ref.read(discoveryPrivacyProvider).isOptedOut &&
        ref.read(serverDiscoveryAccessProvider);
    final nextExplicit = !wantsDiscovery;
    if (state.sort == sort && _hasExplicitSort == nextExplicit) return;
    _hasExplicitSort = nextExplicit;
    _resetDiscoverySession();
    state = state.copyWith(sort: sort);
    _applySortAndFilter();
    if (state.initialItems.isEmpty || wantsDiscovery) {
      refreshList(showSkeleton: true);
    }
  }

  /// تطبيق فلاتر البحث والأسعار دون تغيير تبويب الفئة النشط على الشاشة
  void setFilter(AppFilterResult? filter) {
    final normalizedFilter = filter?.copyWith(
      selectedCategories: const <int>{},
      selectedCategoryNames: const <int, String>{},
      categoryNavigationPath: const <CategoryFacetItem>[],
    );
    final count = normalizedFilter != null
        ? AppFilterUtils.countActive(normalizedFilter, state.facets?.priceRange)
        : 0;

    state = state.copyWith(
      filterResult: () => normalizedFilter,
      activeFilterCount: count,
    );
    _applySortAndFilter();
    if (state.initialItems.isEmpty || normalizedFilter != null) {
      refreshList(showSkeleton: true);
    }
  }

  /// إعادة تعيين فلاتر الورقة مع الإبقاء على الفئة النشطة في الشريط العلوي
  void clearFilters() {
    state = state.copyWith(filterResult: () => null, activeFilterCount: 0);
    _applySortAndFilter();
    if (state.initialItems.isEmpty) {
      refreshList(showSkeleton: true);
    }
  }

  void _applySortAndFilter() {
    final base = state.initialItems.isNotEmpty
        ? state.initialItems
        : state.items;
    final sorted = _service.applySort(list: base, sort: state.sort);
    final filtered = _service.applyFilters(
      list: sorted,
      filterResult: state.filterResult,
    );
    state = state.copyWith(items: filtered);
  }
}

/// موفر تفاصيل المنتج بالعائلة [productDetailsFamily]
final productDetailsFamily =
    NotifierProvider.family<
      ProductDetailsNotifier,
      ProductDetailsState,
      String
    >((arg) => ProductDetailsNotifier(arg));

/// متحكم تفاصيل المنتج وخيارات المقاس والألوان والمراجعات
class ProductDetailsNotifier extends Notifier<ProductDetailsState> {
  ProductDetailsNotifier(this.arg);

  final String arg;

  IProductsRepository get _repo => ref.read(productsRepositoryProvider);
  ProductDetailsService get _service => ref.read(productDetailsServiceProvider);

  @override
  ProductDetailsState build() {
    // الاستماع لتغيرات المفضلة دون إعادة بناء كامل المتحكم وحذف بيانات المنتج المحملة
    ref.listen<WishlistState>(wishlistProvider, (previous, next) {
      final nextFav = next.isInWishlist(arg);
      if (state.isFavorite != nextFav) {
        state = state.copyWith(isFavorite: nextFav);
      }
    });

    final isFav = ref.read(wishlistProvider).isInWishlist(arg);
    return ProductDetailsState.initial().copyWith(
      isFavorite: isFav,
      isLoading: true,
    );
  }

  /// تحميل المنتج من الكائن الأولي أو عبر المستودع
  Future<void> loadProduct({HomeProductItem? initialItem, dynamic args}) async {
    state = state.copyWith(
      isLoading: true,
      errorMessage: () => null,
      product: initialItem != null ? () => initialItem : null,
    );

    final map = (args is Map) ? args : const {};

    final reviews = _service.resolveReviews(map['reviews']);
    final mostPopular = _service.resolveItems(map['mostPopular']);
    final fallbackSimilar = _service.excludeCurrentProduct(
      _service.resolveItems(map['recommended']),
      arg,
    );

    // 2. جلب كامل تفاصيل المنتج الحقيقية (المعرض، المتغيرات والأسعار، الوصف والمحتوى) من خادم Laravel API
    try {
      final product = await _repo.getProductById(arg);
      if (product == null) {
        if (initialItem != null) {
          final similar = await _loadSimilarProducts(
            categoryId: initialItem.categoryId,
            fallback: fallbackSimilar,
          );
          _initFromProduct(
            item: initialItem,
            reviews: reviews,
            mostPopular: mostPopular,
            recommended: similar,
            incomingColor: map['selectedColorId'] ?? map['selectedColor'],
            incomingSize: map['selectedSize'],
            rawGroups: map['attributeGroups'],
          );
        } else {
          state = state.copyWith(
            isLoading: false,
            errorMessage: () => 'Product not found',
          );
        }
        return;
      }

      final isFav = ref.read(wishlistProvider).isInWishlist(product.productId);
      state = state.copyWith(isFavorite: isFav);

      // Record best-effort product_viewed interaction (no-op while flag is disabled).
      // Lifecycle-aware product_engaged_view (8s active foreground only) is owned
      // by ProductDetailsScreen using WidgetsBindingObserver + route visibility.
      final parsedPid = int.tryParse(product.productId);
      if (parsedPid != null && parsedPid > 0) {
        final queue = ref.read(discoveryEventQueueProvider);
        final flusher = ref.read(discoveryEventFlusherProvider);
        if (queue.enqueue(
          productId: parsedPid,
          type: DiscoveryClientEventType.viewed,
          dedupSessionKey: 'details_${product.productId}',
        )) {
          flusher.onEventEnqueued();
        }
      }

      // Render product details immediately without blocking on reviews & similar products.
      _initFromProduct(
        item: product,
        reviews: reviews,
        mostPopular: mostPopular,
        recommended: fallbackSimilar,
        isLoadingSimilar: fallbackSimilar.isEmpty,
        incomingColor: state.selectedColorId.isNotEmpty
            ? state.selectedColorId
            : (map['selectedColorId'] ?? map['selectedColor']),
        incomingSize: state.selectedSize.isNotEmpty
            ? state.selectedSize
            : map['selectedSize'],
        rawGroups: map['attributeGroups'],
      );

      // Fetch reviews and similar products in parallel in the background.
      final results = await Future.wait<dynamic>([
        _repo.getProductReviews(product.productId).catchError((_) => reviews),
        _loadSimilarProducts(
          categoryId: product.categoryId ?? initialItem?.categoryId,
          fallback: fallbackSimilar,
        ).catchError((_) => fallbackSimilar),
      ]);
      if (!ref.mounted) return;

      final fetchedReviews = results[0] as List<ProductReview>;
      final similar = results[1] as List<HomeProductItem>;
      state = state.copyWith(
        reviews: fetchedReviews,
        recommended: similar,
        isLoadingSimilar: false,
      );
    } catch (_) {
      if (initialItem != null) {
        final similar = await _loadSimilarProducts(
          categoryId: initialItem.categoryId,
          fallback: fallbackSimilar,
        );
        _initFromProduct(
          item: initialItem,
          reviews: reviews,
          mostPopular: mostPopular,
          recommended: similar,
          incomingColor: map['selectedColorId'] ?? map['selectedColor'],
          incomingSize: map['selectedSize'],
          rawGroups: map['attributeGroups'],
        );
      } else {
        state = state.copyWith(
          isLoading: false,
          errorMessage: () => 'Failed to load product details',
        );
      }
    }
  }

  Future<List<HomeProductItem>> _loadSimilarProducts({
    required String? categoryId,
    required List<HomeProductItem> fallback,
  }) async {
    try {
      final fetched = await _repo.getProducts(
        limit: 8,
        sort: ListingSort.popular,
        categoryId: categoryId,
      );
      final filtered = _service.excludeCurrentProduct(fetched, arg);
      if (filtered.isNotEmpty) return filtered;

      if (categoryId != null && categoryId.isNotEmpty) {
        final general = await _repo.getProducts(
          limit: 8,
          sort: ListingSort.popular,
        );
        final generalFiltered = _service.excludeCurrentProduct(general, arg);
        if (generalFiltered.isNotEmpty) return generalFiltered;
      }
    } catch (_) {
      // نبقي على القائمة الاحتياطية إذا تعذر جلب المنتجات المشابهة
    }
    return fallback;
  }

  void _initFromProduct({
    required HomeProductItem item,
    required List<ProductReview> reviews,
    required List<HomeProductItem> mostPopular,
    required List<HomeProductItem> recommended,
    bool isLoadingSimilar = false,
    dynamic incomingColor,
    dynamic incomingSize,
    dynamic rawGroups,
  }) {
    final groups = item.attributeGroups.isNotEmpty
        ? item.attributeGroups
        : (rawGroups is List<ProductAttributeGroup>
              ? rawGroups
              : <ProductAttributeGroup>[]);

    final attrs = <String, String>{};
    String defaultColor = '';
    String defaultSize = '';

    // 1. إذا كان للمنتج متغيرات (variations)، نعين أول تشكيلة متوفرة في المخزون افتراضياً
    if (item.variations.isNotEmpty) {
      final initialVariation = item.variations.firstWhere(
        (v) => v.stockQty > 0,
        orElse: () => item.variations.first,
      );
      for (final combo in initialVariation.combinations) {
        attrs[combo.variationId.toString()] = combo.valueId.toString();

        final vNameLower = combo.variationName.toLowerCase();
        if (vNameLower.contains('color') ||
            vNameLower.contains('لون') ||
            combo.valueColor.startsWith('#')) {
          if (defaultColor.isEmpty) defaultColor = combo.valueId.toString();
        } else if (vNameLower.contains('size') ||
            vNameLower.contains('مقاس') ||
            vNameLower.contains('قياس')) {
          if (defaultSize.isEmpty) defaultSize = combo.valueName;
        }
      }
    }

    // 2. ضمان وجود اختيار افتراضي لكل مجموعة خصائص
    for (final g in groups) {
      if (!attrs.containsKey(g.id) && g.options.isNotEmpty) {
        attrs[g.id] = g.options.first.id;
      }
      if (g.type == ProductAttributeType.color &&
          defaultColor.isEmpty &&
          g.options.isNotEmpty) {
        defaultColor = attrs[g.id] ?? g.options.first.id;
      } else if (g.isSizeGroup && defaultSize.isEmpty && g.options.isNotEmpty) {
        final selectedOptId = attrs[g.id] ?? g.options.first.id;
        defaultSize = g.options
            .firstWhere(
              (o) => o.id == selectedOptId,
              orElse: () => g.options.first,
            )
            .label;
      }
    }

    // 3. مطابقة القيم الخارجية (incomingColor أو incomingSize) إن وجدت
    if (incomingColor != null && incomingColor.toString().isNotEmpty) {
      final colorStr = incomingColor.toString();
      defaultColor = colorStr;
      for (final g in groups) {
        if (g.type == ProductAttributeType.color) {
          attrs[g.id] = colorStr;
          break;
        }
      }
    }
    if (incomingSize != null && incomingSize.toString().isNotEmpty) {
      final sizeStr = incomingSize.toString();
      defaultSize = sizeStr;
      for (final g in groups) {
        if (g.type == ProductAttributeType.text) {
          attrs[g.id] = sizeStr;
          break;
        }
      }
    }

    final isFav = ref.read(wishlistProvider).isInWishlist(item.id);
    final minQty = item.effectiveMinPurchaseQty;
    final initialVariation = item.hasVariation
        ? item.findMatchingVariation(
            colorId: defaultColor,
            size: defaultSize,
            attributes: attrs,
            requireExactMatch: groups.isNotEmpty,
          )
        : null;
    final stockLimit = item.hasVariation
        ? (item.variations.isNotEmpty
            ? initialVariation?.stockQty
            : item.stockQty)
        : item.stockQty;
    final purchaseMax = item.effectiveMaxPurchaseQty;
    final maxAllowed = stockLimit == null
        ? purchaseMax
        : (purchaseMax == null
            ? stockLimit
            : (stockLimit < purchaseMax ? stockLimit : purchaseMax));
    var resolvedQty = state.quantity > minQty ? state.quantity : minQty;
    if (maxAllowed != null && maxAllowed > 0 && resolvedQty > maxAllowed) {
      resolvedQty = maxAllowed;
    }

    state = state.copyWith(
      product: () => item,
      isLoading: false,
      selectedColorId: defaultColor,
      selectedSize: defaultSize,
      selectedAttributes: attrs,
      attributeGroups: groups,
      reviews: reviews,
      mostPopular: mostPopular,
      recommended: recommended,
      isLoadingSimilar: isLoadingSimilar,
      isFavorite: isFav,
      quantity: resolvedQty,
    );
  }

  /// اختيار سمة أو متغير من خيارات المنتج مع إعادة تقييم توافق الخصائص الأخرى
  void selectAttribute(String groupId, String optionId) {
    final variations = state.variations;
    var nextAttrs = Map<String, String>.from(state.selectedAttributes);
    nextAttrs[groupId] = optionId;

    if (variations.isNotEmpty) {
      final hasInStockOption = variations.any(
        (v) =>
            v.stockQty > 0 &&
            v.combinations.any(
              (c) =>
                  c.variationId.toString() == groupId &&
                  c.valueId.toString() == optionId,
            ),
      );
      if (!hasInStockOption) {
        return;
      }

      final exactExists = variations.any(
        (v) => v.stockQty > 0 && v.matches(selectedAttributes: nextAttrs),
      );

      if (!exactExists) {
        // إعادة تقييم الخصائص الأخرى باختيار أقرب متغير متوافق (يفضل المتوفر في المخزون)
        final candidates = variations
            .where(
              (v) => v.combinations.any(
                (c) =>
                    c.variationId.toString() == groupId &&
                    c.valueId.toString() == optionId,
              ),
            )
            .toList();

        candidates.sort((a, b) {
          final stockCmp = (b.stockQty > 0 ? 1 : 0).compareTo(
            a.stockQty > 0 ? 1 : 0,
          );
          if (stockCmp != 0) return stockCmp;
          int overlap(ProductVariationItem v) {
            var count = 0;
            for (final c in v.combinations) {
              if (state.selectedAttributes[c.variationId.toString()] ==
                  c.valueId.toString()) {
                count++;
              }
            }
            return count;
          }

          return overlap(b).compareTo(overlap(a));
        });

        if (candidates.isNotEmpty) {
          final rebuilt = <String, String>{};
          for (final c in candidates.first.combinations) {
            rebuilt[c.variationId.toString()] = c.valueId.toString();
          }
          nextAttrs = rebuilt;
        }
      }
    }

    String nextColor = state.selectedColorId;
    String nextSize = state.selectedSize;

    for (final g in state.attributeGroups) {
      final selectedId = nextAttrs[g.id];
      if (selectedId == null) continue;
      if (g.type == ProductAttributeType.color) {
        nextColor = selectedId;
      } else if (g.isSizeGroup) {
        for (final opt in g.options) {
          if (opt.id == selectedId) {
            nextSize = opt.label;
            break;
          }
        }
      }
    }

    final nextState = state.copyWith(
      selectedAttributes: nextAttrs,
      selectedColorId: nextColor,
      selectedSize: nextSize,
    );
    final nextMin = nextState.minPurchaseQuantity;
    final nextMax = nextState.maxAllowedQuantity;
    var adjustedQty = nextState.quantity < nextMin ? nextMin : nextState.quantity;
    if (nextMax != null && nextMax > 0 && adjustedQty > nextMax) {
      adjustedQty = nextMax;
    }
    state = nextState.copyWith(quantity: adjustedQty);
  }

  void selectThumb(int index) {
    if (index >= 0 && index < state.variationImages.length) {
      state = state.copyWith(selectedThumb: index);
    }
  }

  void setSelectedColor(String colorId) => selectAttribute('color', colorId);
  void setSelectedSize(String size) => selectAttribute('size', size);

  void setDelivery(String id) {
    state = state.copyWith(deliverySelected: id);
  }

  void incrementQuantity() {
    final maximum = state.maxAllowedQuantity;
    if (maximum != null && state.quantity >= maximum) return;
    state = state.copyWith(quantity: state.quantity + 1);
  }

  void decrementQuantity() {
    final minimum = state.minPurchaseQuantity;
    if (state.quantity > minimum) {
      state = state.copyWith(quantity: state.quantity - 1);
    }
  }

  /// التبديل المباشر لحالة المفضلة عبر [wishlistProvider]
  void toggleFavorite([BuildContext? context]) {
    final current = state.product;
    if (current == null) return;

    final wasFavorite = state.isFavorite;
    ref.read(wishlistProvider.notifier).toggleWishlist(current);

    final nowFavorite = ref.read(wishlistProvider).isInWishlist(current.id);
    state = state.copyWith(isFavorite: nowFavorite);

    if (!wasFavorite && nowFavorite && context != null) {
      FavoriteAddedDialog.show(context);
    }
  }

  /// إضافة المنتج الحالي للسلة مع كامل خيارات المتغيرات والكمية
  /// يعيد true إذا نجحت الإضافة، أو false إذا تعذرت أو كان CartController غير مسجل أو المستخدم زائر
  bool addToCart([BuildContext? context]) {
    final current = state.product;
    if (current == null) {
      AppToast.error(Tk.commonError.tr);
      return false;
    }

    if (state.isOutOfStock) {
      AppToast.error('هذا المنتج غير متوفر حالياً');
      return false;
    }

    final minQty = state.minPurchaseQuantity;
    final stockLimit = state.availableQuantity;
    if (stockLimit != null && stockLimit < minQty) {
      AppToast.error('المخزون المتاح أقل من الحد الأدنى للشراء ($minQty)');
      return false;
    }
    final maxAllowed = state.maxAllowedQuantity;
    if (state.quantity < minQty) {
      state = state.copyWith(quantity: minQty);
    } else if (maxAllowed != null && state.quantity > maxAllowed) {
      state = state.copyWith(quantity: maxAllowed);
    }

    final session = ref.read(authSessionProvider);
    if (!session.isAuthenticated || session.isGuest) {
      final ctx = context ?? AppNav.currentContext;
      if (ctx != null) {
        GuestAuthPromptDialog.show(
          ctx,
          returnRoute: AppNav.currentRoute,
          returnArgs: AppNav.currentArguments,
        );
      }
      return false;
    }

    try {
      final variantText = AppProductUtils.joinInline(state.selectedOptionChips);
      final stableKey = state.stableVariantKey;

      final effectivePrice = state.price;
      final selectedOptionImg = state.selectedOptionImageUrl;
      final effectiveItem = current.copyWith(
        price: effectivePrice,
        stockText: state.stockText,
        stockQty: state.selectedVariation?.stockQty ?? current.stockQty,
        imageUrl: (selectedOptionImg != null && selectedOptionImg.isNotEmpty)
            ? selectedOptionImg
            : current.imageUrl,
      );

      final added = ref
          .read(cartProvider.notifier)
          .addToCart(
            effectiveItem,
            quantity: state.quantity,
            variantText: variantText.trim().isEmpty ? null : variantText,
            stableVariantId: stableKey.trim().isEmpty ? null : stableKey,
            productVariationId: state.selectedVariation?.id,
            rating: state.hasReviews ? state.averageRating : null,
            reviewsCount: state.hasReviews ? state.reviewsCount : null,
          );

      if (!added) {
        final reason = ref
            .read(cartProvider.notifier)
            .getAddToCartBlockedReason(
              effectiveItem,
              productVariationId: state.selectedVariation?.id,
            );
        if (reason != null) {
          AppToast.error(reason);
        }
        return false;
      }

      final ctx = context ?? AppNav.currentContext;
      if (ctx != null) {
        CartAddedDialog.show(ctx);
      }
      return true;
    } catch (e) {
      AppToast.error(e.toString());
      return false;
    }
  }

  /// الشراء الفوري والانتقال للدفع
  void buyNow([BuildContext? context]) {
    final current = state.product;
    if (current == null) return;

    if (state.isOutOfStock) {
      AppToast.error('هذا المنتج غير متوفر حالياً');
      return;
    }

    final minQty = state.minPurchaseQuantity;
    final stockLimit = state.availableQuantity;
    if (stockLimit != null && stockLimit < minQty) {
      AppToast.error('المخزون المتاح أقل من الحد الأدنى للشراء ($minQty)');
      return;
    }
    final maxAllowed = state.maxAllowedQuantity;
    if (state.quantity < minQty) {
      state = state.copyWith(quantity: minQty);
    } else if (maxAllowed != null && state.quantity > maxAllowed) {
      state = state.copyWith(quantity: maxAllowed);
    }

    final session = ref.read(authSessionProvider);
    if (!session.isAuthenticated || session.isGuest) {
      final ctx = context ?? AppNav.currentContext;
      if (ctx != null) {
        GuestAuthPromptDialog.show(
          ctx,
          returnRoute: AppNav.currentRoute,
          returnArgs: AppNav.currentArguments,
        );
      }
      return;
    }

    final variantText = AppProductUtils.joinInline(state.selectedOptionChips);
    final stableKey = state.stableVariantKey;
    final effectivePrice = state.price;
    final selectedOptionImg = state.selectedOptionImageUrl;
    final effectiveItem = current.copyWith(
      price: effectivePrice,
      stockText: state.stockText,
      stockQty: state.selectedVariation?.stockQty ?? current.stockQty,
      imageUrl: (selectedOptionImg != null && selectedOptionImg.isNotEmpty)
          ? selectedOptionImg
          : current.imageUrl,
    );

    final added = ref
        .read(cartProvider.notifier)
        .addToCart(
          effectiveItem,
          quantity: state.quantity,
          variantText: variantText.trim().isEmpty ? null : variantText,
          stableVariantId: stableKey.trim().isEmpty ? null : stableKey,
          productVariationId: state.selectedVariation?.id,
          rating: state.hasReviews ? state.averageRating : null,
          reviewsCount: state.hasReviews ? state.reviewsCount : null,
        );

    if (added) {
      AppNav.toNamed(AppRoutes.payment);
    } else {
      final reason = ref
          .read(cartProvider.notifier)
          .getAddToCartBlockedReason(
            effectiveItem,
            productVariationId: state.selectedVariation?.id,
          );
      if (reason != null) {
        AppToast.error(reason);
      }
    }
  }

  /// مشاركة رابط المنتج العام عبر share_code فقط دون كشف المعرف الداخلي
  Future<void> shareProduct() async {
    final current = state.product;
    if (current == null) return;

    final rawShareUrl = current.shareUrl?.trim() ?? '';
    final rawShareCode = current.shareCode?.trim() ?? '';
    final productUrl = rawShareUrl.isNotEmpty
        ? rawShareUrl
        : (rawShareCode.isNotEmpty
              ? '${AppEnv.webBaseUrl}/p/$rawShareCode'
              : '');

    final shareText = productUrl.isNotEmpty
        ? '${state.title}\n$productUrl'
        : '${state.title}\n${AppEnv.webBaseUrl}/download';

    try {
      await SharePlus.instance.share(
        ShareParams(text: shareText, subject: state.title),
      );
    } on MissingPluginException {
      await Clipboard.setData(ClipboardData(text: shareText));
      AppToast.copied(message: Tk.commonCopied.tr, title: Tk.commonDone.tr);
    }
  }
}

class FlashSaleState {
  final int selectedDiscount;
  final List<int> discounts;
  final List<HomeProductItem> products;
  final bool isLoading;
  final int hh;
  final int mm;
  final int ss;
  final ListingSort sort;
  final String? errorMessage;
  final FilterFacets? facets;
  final AppFilterResult? filterResult;
  final int activeFiltersCount;

  const FlashSaleState({
    this.selectedDiscount = 0,
    this.discounts = const [0, 10, 20, 30, 40, 50],
    this.products = const [],
    this.isLoading = false,
    this.hh = 0,
    this.mm = 0,
    this.ss = 0,
    this.sort = ListingSort.relevance,
    this.errorMessage,
    this.facets,
    this.filterResult,
    this.activeFiltersCount = 0,
  });

  FlashSaleState copyWith({
    int? selectedDiscount,
    List<int>? discounts,
    List<HomeProductItem>? products,
    bool? isLoading,
    int? hh,
    int? mm,
    int? ss,
    ListingSort? sort,
    String? Function()? errorMessage,
    FilterFacets? Function()? facets,
    AppFilterResult? Function()? filterResult,
    int? activeFiltersCount,
  }) {
    return FlashSaleState(
      selectedDiscount: selectedDiscount ?? this.selectedDiscount,
      discounts: discounts ?? this.discounts,
      products: products ?? this.products,
      isLoading: isLoading ?? this.isLoading,
      hh: hh ?? this.hh,
      mm: mm ?? this.mm,
      ss: ss ?? this.ss,
      sort: sort ?? this.sort,
      errorMessage: errorMessage != null ? errorMessage() : this.errorMessage,
      facets: facets != null ? facets() : this.facets,
      filterResult: filterResult != null ? filterResult() : this.filterResult,
      activeFiltersCount: activeFiltersCount ?? this.activeFiltersCount,
    );
  }
}

final flashSaleProvider = NotifierProvider<FlashSaleNotifier, FlashSaleState>(
  FlashSaleNotifier.new,
);

class FlashSaleNotifier extends Notifier<FlashSaleState> {
  final FlashSaleService _service = FlashSaleService();
  IProductsRepository get _repo => ref.read(productsRepositoryProvider);
  List<HomeProductItem> _allDiscounted = const [];

  @override
  FlashSaleState build() {
    // استخدام عناصر العروض المتوفرة في الصفحة الرئيسية (خصم فعلي نشط فقط)
    final homeFlashSale = ref.read(homeContentProvider).flashSale;
    final validHomeDiscounts = homeFlashSale
        .where((p) => p.hasDiscount)
        .toList();
    if (validHomeDiscounts.isNotEmpty) {
      _allDiscounted = validHomeDiscounts;
    }

    Future.microtask(() => refresh());

    return FlashSaleState(
      products: validHomeDiscounts.isNotEmpty
          ? _service.filterByDiscount(_allDiscounted, 0)
          : const [],
      isLoading: validHomeDiscounts.isEmpty,
    );
  }

  Future<void> refresh({bool forceRefresh = false}) async {
    if (state.products.isEmpty) {
      state = state.copyWith(isLoading: true, errorMessage: () => null);
    } else {
      state = state.copyWith(errorMessage: () => null);
    }
    try {
      final double? minPrice = state.filterResult?.priceRange.start;
      final double? maxPrice = state.filterResult?.priceRange.end;
      final categoryId =
          (state.filterResult?.selectedCategories.isNotEmpty == true)
          ? state.filterResult!.selectedCategories.first.toString()
          : null;
      final brandIds = state.filterResult?.selectedBrandIds.toList();
      final attributes = state.filterResult?.selectedAttributes.map(
        (key, value) => MapEntry(key, value.toList()),
      );
      final inStock = state.filterResult?.inStockOnly == true ? true : null;
      final double? minDiscount;
      if (state.selectedDiscount > 0) {
        minDiscount = state.selectedDiscount.toDouble();
      } else if (state.filterResult?.discountOnly == true) {
        minDiscount = 1.0;
      } else {
        minDiscount = null;
      }

      final hasAdvancedFacets =
          (brandIds != null && brandIds.isNotEmpty) ||
          (attributes != null && attributes.isNotEmpty) ||
          minPrice != null ||
          maxPrice != null ||
          inStock == true;

      // عند اختيار «مقترحة لك» وتفعيل محرك الاكتشاف، رتّب العروض حسب اهتمام العميل أولاً
      final discoveryEnabled =
          ref.read(discoveryEnabledProvider) &&
          ref.read(serverDiscoveryAccessProvider);
      if (state.sort == ListingSort.relevance &&
          discoveryEnabled &&
          !hasAdvancedFacets) {
        final discResult = await ref
            .read(discoveryProductsRepositoryProvider)
            .discover(
              limit: 50,
              categoryId: categoryId,
              hasDiscount: true,
              minDiscount: minDiscount,
              refresh: forceRefresh,
            );

        if (discResult.isLegacyFallback) {
          ref.read(serverDiscoveryAccessProvider.notifier).markDisabled();
        } else if (discResult.status == DiscoveryPageStatus.disabled) {
          ref.read(serverDiscoveryAccessProvider.notifier).markDisabled();
        }

        if (discResult.isOk && discResult.items.isNotEmpty) {
          _allDiscounted = discResult.items
              .where((p) => p.hasDiscount)
              .toList();
          final filtered = _service.filterByDiscount(
            _allDiscounted,
            state.selectedDiscount,
          );
          state = state.copyWith(
            products: filtered,
            isLoading: false,
            errorMessage: () => null,
          );
          return;
        }
      }

      final envelope = await _repo.getProductsWithFacets(
        page: 1,
        limit: 50,
        sort: state.sort,
        minPrice: minPrice,
        maxPrice: maxPrice,
        categoryId: categoryId,
        brandIds: brandIds,
        attributes: attributes,
        inStock: inStock,
        minDiscount: minDiscount,
        isFlashSale: true,
        categoryFacetsMode: 'roots',
        forceRefresh: forceRefresh,
        skipFacets: false,
      );

      // حصر المنتجات حصراً على المنتجات التي تملك خصماً فعلياً نشطاً
      _allDiscounted = envelope.items.where((p) => p.hasDiscount).toList();
      final filtered = _service.filterByDiscount(
        _allDiscounted,
        state.selectedDiscount,
      );
      state = state.copyWith(
        products: filtered,
        facets: () => envelope.facets ?? state.facets,
        isLoading: false,
        errorMessage: () => null,
      );
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: () =>
            state.products.isEmpty ? 'تعذر تحميل العروض السريعة' : null,
      );
    }
  }

  void setSort(ListingSort sort) {
    if (state.sort == sort) return;
    state = state.copyWith(sort: sort);
    refresh();
  }

  Future<void> openFilters(BuildContext context) async {
    CancelToken? facetsCancelToken;
    AppFilterResult? result;
    try {
      result = await showModalBottomSheet<AppFilterResult>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => AppFilterSheet(
          initial: state.filterResult,
          facets: state.facets,
          onLoadBrands: (query) =>
              AppFilterUtils.loadBrands(_repo, search: query),
          onLoadFacets: (categoryId) async {
            facetsCancelToken?.cancel();
            final token = CancelToken();
            facetsCancelToken = token;
            final res = await _repo.getProductsWithFacets(
              page: 1,
              limit: 1,
              categoryId: categoryId?.toString(),
              isFlashSale: true,
              skipFacets: false,
              cancelToken: token,
            );
            return res.facets;
          },
        ),
      );
    } finally {
      facetsCancelToken?.cancel();
    }

    if (result != null) {
      setFilter(result);
    }
  }

  void setFilter(AppFilterResult? filter) {
    final count = filter != null
        ? AppFilterUtils.countActive(filter, state.facets?.priceRange)
        : 0;
    state = state.copyWith(
      filterResult: () => filter,
      activeFiltersCount: count,
    );
    refresh();
  }

  void clearFilters() {
    state = state.copyWith(filterResult: () => null, activeFiltersCount: 0);
    refresh();
  }

  void selectDiscount(int discount) {
    final prods = _service.filterByDiscount(_allDiscounted, discount);
    state = state.copyWith(selectedDiscount: discount, products: prods);
  }

  void openProduct(HomeProductItem item) {
    AppNav.toNamed(
      AppRoutes.product,
      arguments: {
        'item': item,
        'selectedColorId': item.availableColors.isNotEmpty
            ? item.availableColors.first.id
            : null,
        'selectedSize': item.availableSizes.isNotEmpty
            ? item.availableSizes.first
            : null,
      },
    );
  }
}

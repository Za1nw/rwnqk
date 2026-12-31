import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/di/core_providers.dart';
import 'package:rwnaqk_frontend/core/routing/app_nav.dart';
import 'package:rwnaqk_frontend/core/utils/app_filter_utils.dart';
import 'package:rwnaqk_frontend/modules/cart/providers/cart_providers.dart';
import 'package:rwnaqk_frontend/modules/catalog/models/products_listing_state.dart';
import 'package:rwnaqk_frontend/modules/catalog/providers/catalog_providers.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/active_filters_strip.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/app_filter_sheet.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/listing_controls_bar.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/listing_grid.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/listing_banners_slider.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/listing_experience_header.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/listing_loading_more.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/listing_sort_sheet.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/listing_states.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/listing_subcategories_bar.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/listing_top_bar.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_banner_item.dart';
import 'package:rwnaqk_frontend/modules/home/providers/home_providers.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/banner_navigation.dart';
import 'package:rwnaqk_frontend/modules/wishlist/providers/wishlist_providers.dart';
import 'package:rwnaqk_frontend/routes/app_routes.dart';

class ProductsListingScreen extends ConsumerStatefulWidget {
  final bool hasBottomNav;
  final Map<String, dynamic>? initialArgs;

  const ProductsListingScreen({
    super.key,
    this.hasBottomNav = false,
    this.initialArgs,
  });

  @override
  ConsumerState<ProductsListingScreen> createState() =>
      _ProductsListingScreenState();
}

class _ProductsListingScreenState extends ConsumerState<ProductsListingScreen> {
  final ScrollController _scrollController = ScrollController();
  bool _initialized = false;
  late final int _instanceId = identityHashCode(this);

  NotifierProvider<ProductsListingNotifier, ProductsListingState>
  get _listingProvider => widget.hasBottomNav
      ? tabProductsListingProvider
      : productsListingFamily(_instanceId);

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      final args =
          widget.initialArgs ?? ModalRoute.of(context)?.settings.arguments;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ref.read(_listingProvider.notifier).initFromArgs(args);
      });
    }
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 240) {
      ref.read(_listingProvider.notifier).loadMore();
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _openFilters(BuildContext context) async {
    final state = ref.read(_listingProvider);
    final repo = ref.read(productsRepositoryProvider);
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
          initialCategoryContextId: state.categoryId != null
              ? int.tryParse(state.categoryId!)
              : null,
          onLoadBrands: (query) => AppFilterUtils.loadBrands(repo, search: query),
          onLoadFacets: (categoryId) async {
            facetsCancelToken?.cancel();
            final token = CancelToken();
            facetsCancelToken = token;
            final multiIds = state.selectedLeafCategoryIds.length > 1
                ? (state.selectedLeafCategoryIds.toList()..sort())
                : null;
            final res = await repo.getProductsWithFacets(
              page: 1,
              limit: 1,
              categoryId: multiIds == null ? categoryId?.toString() : null,
              categoryIds: multiIds,
              search: state.searchQuery,
              isFlashSale: state.isFlashSale,
              categoryFacetsMode: 'roots',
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
      ref.read(_listingProvider.notifier).setFilter(result);
    }
  }

  Future<void> _openSort(BuildContext context) async {
    final current = ref.read(_listingProvider).sort;
    final selected = await ListingSortSheet.show(context, current: current);
    if (selected != null) {
      ref.read(_listingProvider.notifier).setSort(selected);
    }
  }

  String? _contextLabelForSource(String source) {
    switch (source) {
      case 'new_items':
        return 'وصل حديثاً';
      case 'most_popular':
        return 'الأكثر طلباً';
      case 'top_products':
        return 'أفضل المنتجات';
      case 'just_for_you':
        return 'مختارة لك';
      case 'flash_sale':
        return 'عروض سريعة';
      default:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(_listingProvider);
    final notifier = ref.read(_listingProvider.notifier);
    final cartCount = ref.watch(cartProvider.select((s) => s.itemCount));
    final wishlistCount = widget.hasBottomNav
        ? ref.watch(wishlistProvider.select((s) => s.itemCount))
        : 0;
    final rawListingBanners = ref.watch(
      homeContentProvider.select(
        (s) => s.bannersFor(BannerPlacements.productsListing),
      ),
    );
    final listingBanners = filterValidBanners(
      rawListingBanners,
      excludeCategoryId: state.categoryId,
    );

    final activeParentId = state.categoryPath.isNotEmpty
        ? state.categoryPath.last.id
        : (state.selectedLeafCategoryIds.isEmpty && state.categoryId != null
              ? int.tryParse(state.categoryId!)
              : (state.initialCategoryId != null
                    ? int.tryParse(state.initialCategoryId!)
                    : null));
    final outerCategoriesAsync = activeParentId != null
        ? ref.watch(listingSubcategoriesProvider(activeParentId))
        : ref.watch(listingRootCategoriesProvider);
    final outerCategories = outerCategoriesAsync.value ?? const [];

    final isLoading = state.isLoading;
    final error = state.errorMessage;
    final items = state.items;
    final displayCount = state.totalCount ?? items.length;
    final showGrid = !isLoading && error == null && items.isNotEmpty;
    final showListingBanners =
        state.source != 'banner_offer' &&
        listingBanners.isNotEmpty &&
        error == null;

    final hasExperienceHeader =
        !widget.hasBottomNav && ListingExperienceHeader.supports(state.source);

    return Scaffold(
      backgroundColor: context.background,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 760;

          return SafeArea(
            top: !hasExperienceHeader,
            bottom: false,
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: isWide ? 1200 : double.infinity,
                ),
                child: RefreshIndicator(
                  color: context.primary,
                  backgroundColor: context.card,
                  onRefresh: () => notifier.refreshList(forceRefresh: true),
                  child: CustomScrollView(
                    controller: _scrollController,
                    physics: const AlwaysScrollableScrollPhysics(
                      parent: BouncingScrollPhysics(),
                    ),
                    slivers: [
                      if (hasExperienceHeader)
                        ListingExperienceHeader(
                          state: state,
                          cartCount: cartCount,
                          isWide: isWide,
                          onBack: () => Navigator.of(context).pop(),
                          onSearch: () => AppNav.toNamed(AppRoutes.search),
                          onCart: () => AppNav.toNamed(AppRoutes.cart),
                        )
                      else
                        ListingTopBar(
                          title: state.title,
                          cartCount: cartCount,
                          wishlistCount: wishlistCount,
                          showWishlistInsteadOfCart: widget.hasBottomNav,
                          showBackButton: !widget.hasBottomNav,
                          onBack: () => Navigator.of(context).pop(),
                          onSearch: () => AppNav.toNamed(AppRoutes.search),
                          onCart: () => AppNav.toNamed(AppRoutes.cart),
                          onWishlist: () => AppNav.toNamed(AppRoutes.wishlist),
                        ),
                      if (outerCategories.isNotEmpty ||
                          state.categoryPath.isNotEmpty ||
                          outerCategoriesAsync.isLoading)
                        SliverToBoxAdapter(
                          child: ListingSubcategoriesBar(
                            categories: outerCategories,
                            showAllPill: true,
                            showBackButton: state.categoryPath.isNotEmpty,
                            isLoading: outerCategoriesAsync.isLoading,
                            selectedCategoryIds: state.selectedLeafCategoryIds,
                            onSelect: notifier.onOuterCategoryTap,
                            onSelectAll: notifier.onOuterAllCategoriesTap,
                            onBack: notifier.onOuterCategoryBack,
                          ),
                        ),
                      if (showListingBanners)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.only(top: 6, bottom: 8),
                            child: ListingBannersSlider(
                              banners: listingBanners,
                            ),
                          ),
                        ),
                      SliverToBoxAdapter(
                        child: ListingControlsBar(
                          count: displayCount,
                          isLoading: isLoading,
                          sort: state.sort,
                          filterCount: state.activeFilterCount,
                          contextLabel: hasExperienceHeader
                              ? null
                              : _contextLabelForSource(state.source),
                          onSortTap: () => _openSort(context),
                          onFilterTap: () => _openFilters(context),
                        ),
                      ),
                      if (state.filterResult != null &&
                          state.activeFilterCount > 0)
                        SliverToBoxAdapter(
                          child: ActiveFiltersStrip(
                            filter: state.filterResult!,
                            facets: state.facets,
                            resultsCount: isLoading ? null : displayCount,
                            onUpdateFilter: notifier.setFilter,
                            onClearAll: notifier.clearFilters,
                            onOpenFilterSheet: () => _openFilters(context),
                            padding: const EdgeInsetsDirectional.fromSTEB(
                              16,
                              4,
                              16,
                              6,
                            ),
                          ),
                        ),
                      const SliverToBoxAdapter(child: SizedBox(height: 8)),
                      if (isLoading)
                        const ListingSkeletonSliver()
                      else if (error != null)
                        ListingErrorSliver(
                          message: error,
                          onRetry: () =>
                              notifier.refreshList(forceRefresh: true),
                        )
                      else if (items.isEmpty)
                        ListingEmptySliver(
                          hasActiveFilters: state.activeFilterCount > 0,
                          onClearFilters: notifier.clearFilters,
                          onRefresh: () =>
                              notifier.refreshList(forceRefresh: true),
                        )
                      else
                        ListingGridSliver(
                          items: items,
                          source: state.source,
                          impressionScopeKey:
                              notifier.impressionScopeKey,
                          onProductImpression: notifier.recordImpression,
                        ),
                      if (showGrid)
                        ListingLoadingMoreSliver(
                          isLoadingMore: state.isLoadingMore,
                        ),
                      SliverToBoxAdapter(
                        child: SizedBox(
                          height: widget.hasBottomNav ? 110 : 24,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

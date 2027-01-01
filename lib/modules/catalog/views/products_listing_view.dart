import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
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
  final ValueNotifier<bool> _showScrollToTop = ValueNotifier<bool>(false);
  final ValueNotifier<bool> _showFloatingBars = ValueNotifier<bool>(false);
  bool _initialized = false;
  late final int _instanceId = identityHashCode(this);
  double _floatingRevealThreshold = 160;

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
    final position = _scrollController.position;
    final pixels = position.pixels;

    final shouldShowTop = pixels > 380;
    if (shouldShowTop != _showScrollToTop.value) {
      _showScrollToTop.value = shouldShowTop;
    }

    if (pixels <= _floatingRevealThreshold) {
      if (_showFloatingBars.value) _showFloatingBars.value = false;
    } else if (position.userScrollDirection == ScrollDirection.forward) {
      if (!_showFloatingBars.value) _showFloatingBars.value = true;
    } else if (position.userScrollDirection == ScrollDirection.reverse) {
      if (_showFloatingBars.value) _showFloatingBars.value = false;
    }

    if (pixels >= position.maxScrollExtent - 240) {
      ref.read(_listingProvider.notifier).loadMore();
    }
  }

  void _scrollToTop() {
    if (!_scrollController.hasClients) return;
    _showFloatingBars.value = false;
    _scrollController.animateTo(
      0,
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _showFloatingBars.dispose();
    _showScrollToTop.dispose();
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
        return 'الأكثر شعبية';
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
    final controlsContextLabel =
        hasExperienceHeader ? null : _contextLabelForSource(state.source);
    final hasCategoriesBar =
        outerCategories.isNotEmpty ||
        state.categoryPath.isNotEmpty ||
        outerCategoriesAsync.isLoading;
    final mediaPadding = MediaQuery.paddingOf(context);
    final bottomInset = mediaPadding.bottom;
    final pinnedHeaderBottom = mediaPadding.top + kToolbarHeight;
    _floatingRevealThreshold =
        (hasExperienceHeader ? 180.0 : 0.0) +
        (showListingBanners ? 160.0 : 0.0) +
        (hasCategoriesBar ? 52.0 : 0.0) +
        72.0;

    return Scaffold(
      backgroundColor: context.background,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 760;

          return Stack(
            children: [
              SafeArea(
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
                              onWishlist: () =>
                                  AppNav.toNamed(AppRoutes.wishlist),
                            ),
                          if (hasCategoriesBar)
                            SliverToBoxAdapter(
                              child: ListingSubcategoriesBar(
                                categories: outerCategories,
                                showAllPill: true,
                                showBackButton: state.categoryPath.isNotEmpty,
                                isLoading: outerCategoriesAsync.isLoading,
                                selectedCategoryIds:
                                    state.selectedLeafCategoryIds,
                                onSelect: notifier.onOuterCategoryTap,
                                onSelectAll: notifier.onOuterAllCategoriesTap,
                                onBack: notifier.onOuterCategoryBack,
                              ),
                            ),
                          if (showListingBanners)
                            SliverToBoxAdapter(
                              child: Padding(
                                padding: const EdgeInsets.only(
                                  top: 6,
                                  bottom: 8,
                                ),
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
                              contextLabel: controlsContextLabel,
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
                              impressionScopeKey: notifier.impressionScopeKey,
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
              ),
              Positioned(
                top: pinnedHeaderBottom,
                left: 0,
                right: 0,
                child: ValueListenableBuilder<bool>(
                  valueListenable: _showFloatingBars,
                  builder: (context, visible, _) {
                    return AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      transitionBuilder: (child, animation) {
                        return SlideTransition(
                          position: Tween<Offset>(
                            begin: const Offset(0, -1),
                            end: Offset.zero,
                          ).animate(animation),
                          child: FadeTransition(
                            opacity: animation,
                            child: child,
                          ),
                        );
                      },
                      child: visible
                          ? Center(
                              key: const ValueKey('listing_floating_bars'),
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxWidth: isWide ? 1200 : double.infinity,
                                ),
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: context.background,
                                    border: Border(
                                      bottom: BorderSide(
                                        color: context.border.withValues(
                                          alpha: 0.7,
                                        ),
                                        width: 0.8,
                                      ),
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withValues(
                                          alpha: 0.06,
                                        ),
                                        blurRadius: 8,
                                        offset: const Offset(0, 3),
                                      ),
                                    ],
                                  ),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (hasCategoriesBar)
                                        ListingSubcategoriesBar(
                                          categories: outerCategories,
                                          showAllPill: true,
                                          showBackButton:
                                              state.categoryPath.isNotEmpty,
                                          isLoading:
                                              outerCategoriesAsync.isLoading,
                                          selectedCategoryIds:
                                              state.selectedLeafCategoryIds,
                                          onSelect: notifier.onOuterCategoryTap,
                                          onSelectAll:
                                              notifier.onOuterAllCategoriesTap,
                                          onBack: notifier.onOuterCategoryBack,
                                        ),
                                      ListingControlsBar(
                                        count: displayCount,
                                        isLoading: isLoading,
                                        sort: state.sort,
                                        filterCount: state.activeFilterCount,
                                        contextLabel: controlsContextLabel,
                                        onSortTap: () => _openSort(context),
                                        onFilterTap: () =>
                                            _openFilters(context),
                                      ),
                                      const SizedBox(height: 4),
                                    ],
                                  ),
                                ),
                              ),
                            )
                          : const SizedBox.shrink(
                              key: ValueKey('listing_floating_bars_hidden'),
                            ),
                    );
                  },
                ),
              ),
              PositionedDirectional(
                end: 16,
                bottom: (widget.hasBottomNav ? 96 : 20) + bottomInset,
                child: ValueListenableBuilder<bool>(
                  valueListenable: _showScrollToTop,
                  builder: (context, visible, _) {
                    return IgnorePointer(
                      ignoring: !visible,
                      child: AnimatedSlide(
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOutCubic,
                        offset: visible ? Offset.zero : const Offset(0, 0.35),
                        child: AnimatedOpacity(
                          duration: const Duration(milliseconds: 200),
                          opacity: visible ? 1 : 0,
                          child: _ScrollToTopButton(onTap: _scrollToTop),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ScrollToTopButton extends StatelessWidget {
  final VoidCallback onTap;

  const _ScrollToTopButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'العودة للأعلى',
      child: Tooltip(
        message: 'العودة للأعلى',
        child: Material(
          key: const ValueKey('listing_scroll_to_top_btn'),
          color: Colors.transparent,
          elevation: 0,
          child: InkWell(
            onTap: onTap,
            customBorder: const CircleBorder(),
            child: Ink(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: BrandGradients.royalBurgundy,
                border: Border.all(
                  color: BrandColors.gold.withValues(alpha: 0.55),
                  width: 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: BrandColors.burgundy.withValues(alpha: 0.28),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: const Icon(
                Icons.keyboard_arrow_up_rounded,
                color: Colors.white,
                size: 26,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

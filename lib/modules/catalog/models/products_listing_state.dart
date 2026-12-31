import 'package:flutter/foundation.dart';
import 'package:rwnaqk_frontend/modules/catalog/controllers/products_listing_service.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/filter_facets_model.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/app_filter_sheet.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_product_item.dart';

/// الحالة غير القابلة للتعديل لشاشة عرض المنتجات والكتالوج [ProductsListingState]
@immutable
class ProductsListingState {
  const ProductsListingState({
    required this.items,
    this.initialItems = const [],
    this.isLoading = false,
    this.isLoadingMore = false,
    this.hasMore = true,
    this.page = 1,
    this.title = 'المنتجات',
    this.source = 'generic',
    this.contextSubtitle,
    this.contextBadge,
    this.contextBannerImageUrl,
    this.bannerId,
    this.errorMessage,
    this.sort = ListingSort.relevance,
    this.filterResult,
    this.activeFilterCount = 0,
    this.categoryId,
    this.brandId,
    this.searchQuery,
    this.isFlashSale,
    this.facets,
    this.totalCount,
    this.categoryPath = const [],
    this.selectedLeafCategoryIds = const <int>{},
    this.initialCategoryId,
    this.initialTitle = 'المنتجات',
    this.initialSource = 'generic',
  });

  final List<HomeProductItem> items;
  final List<HomeProductItem> initialItems;
  final bool isLoading;
  final bool isLoadingMore;
  final bool hasMore;
  final int page;
  final String title;
  final String source;
  final String? contextSubtitle;
  final String? contextBadge;
  final String? contextBannerImageUrl;
  final String? bannerId;
  final String? errorMessage;
  final ListingSort sort;
  final AppFilterResult? filterResult;
  final int activeFilterCount;
  final String? categoryId;
  final int? brandId;
  final String? searchQuery;
  final bool? isFlashSale;
  final FilterFacets? facets;
  final int? totalCount;
  final List<CategoryFacetItem> categoryPath;
  final Set<int> selectedLeafCategoryIds;
  int? get selectedLeafCategoryId => selectedLeafCategoryIds.isNotEmpty
      ? selectedLeafCategoryIds.first
      : null;
  final String? initialCategoryId;
  final String initialTitle;
  final String initialSource;

  factory ProductsListingState.initial() {
    return const ProductsListingState(
      items: <HomeProductItem>[],
      initialItems: <HomeProductItem>[],
      isLoading: false,
      isLoadingMore: false,
      hasMore: true,
      page: 1,
      title: 'المنتجات',
      source: 'generic',
      contextSubtitle: null,
      contextBadge: null,
      contextBannerImageUrl: null,
      bannerId: null,
      errorMessage: null,
      sort: ListingSort.relevance,
      filterResult: null,
      activeFilterCount: 0,
      categoryId: null,
      brandId: null,
      searchQuery: null,
      isFlashSale: null,
      facets: null,
      totalCount: null,
      categoryPath: <CategoryFacetItem>[],
      selectedLeafCategoryIds: <int>{},
      initialCategoryId: null,
      initialTitle: 'المنتجات',
      initialSource: 'generic',
    );
  }

  ProductsListingState copyWith({
    List<HomeProductItem>? items,
    List<HomeProductItem>? initialItems,
    bool? isLoading,
    bool? isLoadingMore,
    bool? hasMore,
    int? page,
    String? title,
    String? source,
    String? Function()? contextSubtitle,
    String? Function()? contextBadge,
    String? Function()? contextBannerImageUrl,
    String? Function()? bannerId,
    String? Function()? errorMessage,
    ListingSort? sort,
    AppFilterResult? Function()? filterResult,
    int? activeFilterCount,
    String? Function()? categoryId,
    int? Function()? brandId,
    String? Function()? searchQuery,
    bool? Function()? isFlashSale,
    FilterFacets? Function()? facets,
    int? Function()? totalCount,
    List<CategoryFacetItem>? categoryPath,
    Set<int>? selectedLeafCategoryIds,
    String? Function()? initialCategoryId,
    String? initialTitle,
    String? initialSource,
  }) {
    return ProductsListingState(
      items: items ?? this.items,
      initialItems: initialItems ?? this.initialItems,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasMore: hasMore ?? this.hasMore,
      page: page ?? this.page,
      title: title ?? this.title,
      source: source ?? this.source,
      contextSubtitle: contextSubtitle != null
          ? contextSubtitle()
          : this.contextSubtitle,
      contextBadge: contextBadge != null ? contextBadge() : this.contextBadge,
      contextBannerImageUrl: contextBannerImageUrl != null
          ? contextBannerImageUrl()
          : this.contextBannerImageUrl,
      bannerId: bannerId != null ? bannerId() : this.bannerId,
      errorMessage: errorMessage != null ? errorMessage() : this.errorMessage,
      sort: sort ?? this.sort,
      filterResult: filterResult != null ? filterResult() : this.filterResult,
      activeFilterCount: activeFilterCount ?? this.activeFilterCount,
      categoryId: categoryId != null ? categoryId() : this.categoryId,
      brandId: brandId != null ? brandId() : this.brandId,
      searchQuery: searchQuery != null ? searchQuery() : this.searchQuery,
      isFlashSale: isFlashSale != null ? isFlashSale() : this.isFlashSale,
      facets: facets != null ? facets() : this.facets,
      totalCount: totalCount != null ? totalCount() : this.totalCount,
      categoryPath: categoryPath ?? this.categoryPath,
      selectedLeafCategoryIds:
          selectedLeafCategoryIds ?? this.selectedLeafCategoryIds,
      initialCategoryId: initialCategoryId != null
          ? initialCategoryId()
          : this.initialCategoryId,
      initialTitle: initialTitle ?? this.initialTitle,
      initialSource: initialSource ?? this.initialSource,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ProductsListingState &&
        listEquals(other.items, items) &&
        listEquals(other.initialItems, initialItems) &&
        other.isLoading == isLoading &&
        other.isLoadingMore == isLoadingMore &&
        other.hasMore == hasMore &&
        other.page == page &&
        other.title == title &&
        other.source == source &&
        other.contextSubtitle == contextSubtitle &&
        other.contextBadge == contextBadge &&
        other.contextBannerImageUrl == contextBannerImageUrl &&
        other.bannerId == bannerId &&
        other.errorMessage == errorMessage &&
        other.sort == sort &&
        other.filterResult == filterResult &&
        other.activeFilterCount == activeFilterCount &&
        other.categoryId == categoryId &&
        other.brandId == brandId &&
        other.searchQuery == searchQuery &&
        other.isFlashSale == isFlashSale &&
        other.facets == facets &&
        other.totalCount == totalCount &&
        listEquals(other.categoryPath, categoryPath) &&
        setEquals(other.selectedLeafCategoryIds, selectedLeafCategoryIds) &&
        other.initialCategoryId == initialCategoryId &&
        other.initialTitle == initialTitle &&
        other.initialSource == initialSource;
  }

  @override
  int get hashCode => Object.hashAll([
    Object.hashAll(items),
    Object.hashAll(initialItems),
    isLoading,
    isLoadingMore,
    hasMore,
    page,
    title,
    source,
    contextSubtitle,
    contextBadge,
    contextBannerImageUrl,
    bannerId,
    errorMessage,
    sort,
    filterResult,
    activeFilterCount,
    categoryId,
    brandId,
    searchQuery,
    isFlashSale,
    facets,
    totalCount,
    Object.hashAll(categoryPath),
    Object.hashAll(selectedLeafCategoryIds),
    initialCategoryId,
    initialTitle,
    initialSource,
  ]);
}

import 'package:dio/dio.dart';
import 'package:rwnaqk_frontend/modules/catalog/controllers/product_details_service.dart';
import 'package:rwnaqk_frontend/modules/catalog/controllers/products_listing_service.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/filter_facets_model.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/product_collection_item.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/product_review.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/repositories/products_repository.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_category_item.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_product_item.dart';

/// تطبيق وهمي (Fake) لمستودع المنتجات يعتمد على البيانات التجريبية الحالية في التطبيق.
///
/// لا يرتبط بـ GetX إطلاقاً ويسمح لاحقاً باستبداله بـ RemoteProductsRepository
/// المرتبط بـ Laravel API دون تغيير أي واجهة في الكنترولر.
class FakeProductsRepository implements IProductsRepository {
  FakeProductsRepository({
    ProductsListingService? listingService,
    ProductDetailsService? detailsService,
  }) : _listingService = listingService ?? ProductsListingService(),
       _detailsService = detailsService ?? ProductDetailsService();

  final ProductsListingService _listingService;
  final ProductDetailsService _detailsService;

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
    final list = _listingService.mockProducts(seed: seed);
    var filtered = list;
    if (isFlashSale == true) {
      filtered = filtered.where((p) => p.isFlashSale || p.hasDiscount).toList();
    }
    if (minPrice != null || maxPrice != null) {
      filtered = filtered.where((p) {
        if (minPrice != null && p.price < minPrice) return false;
        if (maxPrice != null && p.price > maxPrice) return false;
        return true;
      }).toList();
    }
    if (search != null && search.trim().isNotEmpty) {
      final q = search.trim().toLowerCase();
      filtered = filtered
          .where((p) => p.title.toLowerCase().contains(q))
          .toList();
    }
    return _listingService.applySort(list: filtered, sort: sort);
  }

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
    final items = await getProducts(
      seed: page,
      limit: limit,
      sort: sort,
      minPrice: minPrice,
      maxPrice: maxPrice,
      categoryId: categoryId,
      search: search,
      isFeatured: isFeatured,
      isFlashSale: isFlashSale,
      cancelToken: cancelToken,
    );

    FilterFacets? facets;
    if (!skipFacets) {
      facets = const FilterFacets(
        categories: [
          CategoryFacetItem(id: 1, name: 'الملابس', docCount: 15),
          CategoryFacetItem(id: 2, name: 'الأحذية', docCount: 8),
        ],
        brands: [BrandFacetItem(id: 1, name: 'رونق', docCount: 20)],
        attributes: [
          AttributeFacetGroup(
            id: 1,
            name: 'اللون',
            type: 'color',
            values: [
              AttributeFacetValue(
                id: 1,
                name: 'أزرق',
                value: '#2563EB',
                docCount: 5,
              ),
              AttributeFacetValue(
                id: 2,
                name: 'أسود',
                value: '#111827',
                docCount: 7,
              ),
            ],
          ),
        ],
        priceRange: PriceRangeFacet(min: 10.0, max: 200.0),
        discountsCount: 5,
        inStockCount: 20,
      );
    }

    return ProductsEnvelopeResult(
      items: items,
      facets: facets,
      pagination: PaginationMeta(
        currentPage: page,
        lastPage: 5,
        perPage: limit,
        total: 50,
      ),
    );
  }

  @override
  Future<HomeProductItem?> getProductById(String id) async {
    final products = _listingService.mockProducts(seed: 1);
    for (final p in products) {
      if (p.id == id) return p;
    }
    return null;
  }

  @override
  Future<List<ProductReview>> getProductReviews(
    String productId, {
    dynamic rawReviews,
  }) async {
    return _detailsService.resolveReviews(rawReviews);
  }

  @override
  Future<void> addProductReview({
    required String productId,
    required double rating,
    required String comment,
  }) async {}

  @override
  Future<List<HomeProductItem>> searchProducts(
    String query, {
    CancelToken? cancelToken,
  }) async {
    if (cancelToken?.isCancelled == true) return const [];
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return const [];

    final list = _listingService.mockProducts(seed: 1);
    final more = _listingService.mockProducts(seed: 2);
    final all = [...list, ...more];
    return all.where((p) => p.title.toLowerCase().contains(q)).toList();
  }

  @override
  Future<List<HomeCategoryItem>> getCategories({
    String? parentId,
    bool? isFeatured,
    bool? isTop,
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) async {
    return const [
      HomeCategoryItem(
        id: '1',
        name: 'الملابس النسائية',
        count: 120,
        imageUrls: ['https://picsum.photos/200/200?cat=1'],
      ),
      HomeCategoryItem(
        id: '2',
        name: 'الأحذية والحقائب',
        count: 85,
        imageUrls: ['https://picsum.photos/200/200?cat=2'],
      ),
      HomeCategoryItem(
        id: '3',
        name: 'الإكسسوارات',
        count: 45,
        imageUrls: ['https://picsum.photos/200/200?cat=3'],
      ),
      HomeCategoryItem(
        id: '4',
        name: 'العطور ومستحضرات التجميل',
        count: 60,
        imageUrls: ['https://picsum.photos/200/200?cat=4'],
      ),
    ];
  }

  @override
  Future<List<HomeCategoryItem>> getCategoryAncestors(
    String categoryId, {
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) async => const [];

  @override
  Future<List<BrandFacetItem>> getBrands({
    String? search,
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) async => const [BrandFacetItem(id: 1, name: 'رونق', docCount: 20)];

  @override
  Future<PaginatedCollectionsResult> getCollections({
    String? search,
    int page = 1,
    int perPage = 10,
    CancelToken? cancelToken,
  }) async {
    return const PaginatedCollectionsResult(
      items: [],
      meta: CollectionPaginationMeta(),
    );
  }

  @override
  Future<ProductCollectionDetailsResult> getCollectionDetails(
    String slug, {
    int page = 1,
    int perPage = 12,
    CancelToken? cancelToken,
  }) async {
    return ProductCollectionDetailsResult(
      collection: ProductCollectionItem(id: 0, title: '', slug: slug),
      products: const [],
      productsMeta: const CollectionPaginationMeta(perPage: 12),
    );
  }

  @override
  void invalidateCache({
    bool categories = true,
    bool brands = true,
    bool facets = true,
  }) {}
}

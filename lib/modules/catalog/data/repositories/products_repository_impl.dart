import 'package:dio/dio.dart';
import 'package:rwnaqk_frontend/core/constants/app_env.dart';
import 'package:rwnaqk_frontend/core/network/api_client.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/cache/catalog_cache_store.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/catalog_endpoints.dart';
import 'package:rwnaqk_frontend/modules/catalog/controllers/products_listing_service.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/filter_facets_model.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/product_collection_item.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/product_review.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/providers/fake_products_remote_data_source.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/repositories/products_repository.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_category_item.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_product_item.dart';

/// تطبيق مستودع الكتالوج النقي المتصل بخادم Laravel API عبر [ApiClient]
/// مع دعم الكاش المحدود ومنع تكرار الطلبات المتزامنة.
class ProductsRepositoryImpl implements IProductsRepository {
  ProductsRepositoryImpl({
    required ApiClient apiClient,
    FakeProductsRepository? fallbackRepository,
    CatalogCacheStore? cacheStore,
  }) : _api = apiClient,
       _fallback = fallbackRepository ?? FakeProductsRepository(),
       _cache = cacheStore ?? CatalogCacheStore();

  final ApiClient _api;
  final FakeProductsRepository _fallback;
  final CatalogCacheStore _cache;

  CatalogCacheStore get cacheStore => _cache;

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
    if (AppEnv.enableMockData) {
      return _fallback.getProducts(
        seed: seed,
        limit: limit,
        sort: sort,
        minPrice: minPrice,
        maxPrice: maxPrice,
        categoryId: categoryId,
        search: search,
        isFeatured: isFeatured,
        isFlashSale: isFlashSale,
      );
    }

    try {
      final queryParams = <String, dynamic>{
        'limit': limit,
        'page': seed,
        'sort': sort.name,
        'min_price': ?minPrice,
        'max_price': ?maxPrice,
        if (categoryId != null && categoryId.isNotEmpty)
          'category_id': categoryId,
        if (search != null && search.isNotEmpty) 'search': search,
        if (isFeatured != null) 'is_featured': isFeatured ? 1 : 0,
        if (isFlashSale != null) 'is_flash_sale': isFlashSale ? 1 : 0,
      };

      final response = await _api.get<dynamic>(
        CatalogEndpoints.products,
        queryParameters: queryParams,
        cancelToken: cancelToken,
      );

      final data = response.data;
      final rawList = data is Map<String, dynamic> && data['data'] is List
          ? data['data'] as List
          : data is List
          ? data
          : const [];

      return rawList
          .whereType<Map<String, dynamic>>()
          .map((json) => HomeProductItem.fromJson(json))
          .toList();
    } catch (_) {
      // لا نفعّل الـ Mock Fallback تلقائياً عند فشل الـ API لضمان ظهور رسائل الخطأ الحقيقية
      rethrow;
    }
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
    if (AppEnv.enableMockData) {
      return _fallback.getProductsWithFacets(
        page: page,
        limit: limit,
        sort: sort,
        minPrice: minPrice,
        maxPrice: maxPrice,
        categoryId: categoryId,
        categoryIds: categoryIds,
        brandIds: brandIds,
        attributes: attributes,
        inStock: inStock,
        minDiscount: minDiscount,
        maxDiscount: maxDiscount,
        skipFacets: skipFacets,
        search: search,
        isFeatured: isFeatured,
        isFlashSale: isFlashSale,
        categoryFacetsMode: categoryFacetsMode,
        forceRefresh: forceRefresh,
        cancelToken: cancelToken,
      );
    }

    final cacheKey = CatalogCacheStore.envelopeKey(
      page: page,
      limit: limit,
      sort: sort,
      minPrice: minPrice,
      maxPrice: maxPrice,
      categoryId: categoryId,
      categoryIds: categoryIds,
      brandIds: brandIds,
      attributes: attributes,
      inStock: inStock,
      minDiscount: minDiscount,
      maxDiscount: maxDiscount,
      skipFacets: skipFacets,
      search: search,
      isFeatured: isFeatured,
      isFlashSale: isFlashSale,
      categoryFacetsMode: categoryFacetsMode,
    );

    Future<ProductsEnvelopeResult> fetchRemote() async {
      final queryParams = <String, dynamic>{
        'format': 'envelope',
        'limit': limit,
        'page': page,
        'sort': sort.name,
        'min_price': ?minPrice,
        'max_price': ?maxPrice,
        if (categoryIds != null && categoryIds.length > 1)
          'category_ids': categoryIds
        else if (categoryIds != null && categoryIds.length == 1)
          'category_id': categoryIds.first.toString()
        else if (categoryId != null && categoryId.isNotEmpty)
          'category_id': categoryId,
        if (brandIds != null && brandIds.isNotEmpty) 'brand_ids': brandIds,
        if (attributes != null && attributes.isNotEmpty)
          'attributes': attributes.map(
            (key, value) => MapEntry(key.toString(), value),
          ),
        if (inStock != null) 'in_stock': inStock ? 1 : 0,
        'min_discount': ?minDiscount,
        'max_discount': ?maxDiscount,
        if (skipFacets) 'skip_facets': 1,
        if (search != null && search.isNotEmpty) 'search': search,
        if (isFeatured != null) 'is_featured': isFeatured ? 1 : 0,
        if (isFlashSale != null) 'is_flash_sale': isFlashSale ? 1 : 0,
        if (categoryFacetsMode != null && categoryFacetsMode.isNotEmpty)
          'category_facets_mode': categoryFacetsMode,
      };

      final response = await _api.get<dynamic>(
        CatalogEndpoints.products,
        queryParameters: queryParams,
        options: forceRefresh
            ? Options(headers: {'Cache-Control': 'no-cache'})
            : null,
        cancelToken: cancelToken,
      );

      final data = response.data;
      if (data is Map<String, dynamic>) {
        return ProductsEnvelopeResult.fromJson(data);
      }

      return const ProductsEnvelopeResult(
        items: [],
        pagination: PaginationMeta(),
      );
    }

    // عند وجود CancelToken (أثناء الكتابة السريعة أو تبديل الفئات)، نعيد الكاش الفوري إن وُجد
    // ولا ندمج الطلب الملغى داخل _inFlightEnvelopes حتى لا يفشل طلب لاحق بسبب إلغاء سابق.
    if (cancelToken != null && !forceRefresh) {
      final cached = _cache.peekValidEnvelope(cacheKey);
      if (cached != null) {
        return cached;
      }
      final fresh = await fetchRemote();
      if (!cancelToken.isCancelled) {
        _cache.putEnvelope(cacheKey, fresh);
      }
      return fresh;
    }

    if (forceRefresh) {
      final fresh = await fetchRemote();
      // إبطال كاش الفاسيتس والماركات عند التحديث الصريح لضمان ظهور أي تغييرات إتاحة جديدة من لوحة الإدارة.
      _cache.invalidateFacets();
      _cache.invalidateBrands();
      _cache.putEnvelope(cacheKey, fresh);
      return fresh;
    }

    return _cache.getOrLoadEnvelope(
      key: cacheKey,
      loader: fetchRemote,
      forceRefresh: false,
    );
  }

  @override
  Future<HomeProductItem?> getProductById(String id) async {
    if (AppEnv.enableMockData) {
      return _fallback.getProductById(id);
    }

    return _cache.getOrLoadProductDetails(
      id: id,
      loader: () async {
        final response = await _api.get<dynamic>(
          CatalogEndpoints.productDetails(id),
        );
        final data = response.data;
        if (data is Map<String, dynamic>) {
          final productJson = data['data'] is Map<String, dynamic>
              ? data['data'] as Map<String, dynamic>
              : data;
          return HomeProductItem.fromJson(productJson);
        }
        return null;
      },
    );
  }

  @override
  Future<List<ProductReview>> getProductReviews(
    String productId, {
    dynamic rawReviews,
  }) async {
    if (AppEnv.enableMockData) {
      return _fallback.getProductReviews(productId, rawReviews: rawReviews);
    }

    try {
      final response = await _api.get<dynamic>(
        CatalogEndpoints.productReviews(productId),
      );

      final data = response.data;
      final rawList = data is Map<String, dynamic> && data['data'] is List
          ? data['data'] as List
          : data is List
          ? data
          : const [];

      return rawList
          .whereType<Map<String, dynamic>>()
          .map((json) => ProductReview.fromJson(json))
          .toList();
    } catch (_) {
      // لا نفعّل الـ Mock Fallback تلقائياً عند فشل الـ API
      rethrow;
    }
  }

  @override
  Future<void> addProductReview({
    required String productId,
    required double rating,
    required String comment,
  }) async {
    if (AppEnv.enableMockData) {
      return;
    }

    await _api.post<dynamic>(
      CatalogEndpoints.productReviews(productId),
      data: {
        'rating': rating.round().clamp(1, 5),
        'comment': comment,
      },
    );
  }

  @override
  Future<List<HomeProductItem>> searchProducts(
    String query, {
    CancelToken? cancelToken,
  }) async {
    if (AppEnv.enableMockData) {
      return _fallback.searchProducts(query, cancelToken: cancelToken);
    }

    try {
      final response = await _api.get<dynamic>(
        CatalogEndpoints.products,
        queryParameters: {'q': query.trim()},
        cancelToken: cancelToken,
      );

      final data = response.data;
      final rawList = data is Map<String, dynamic> && data['data'] is List
          ? data['data'] as List
          : data is List
          ? data
          : const [];

      return rawList
          .whereType<Map<String, dynamic>>()
          .map((json) => HomeProductItem.fromJson(json))
          .toList();
    } catch (_) {
      rethrow;
    }
  }

  @override
  Future<List<HomeCategoryItem>> getCategories({
    String? parentId,
    bool? isFeatured,
    bool? isTop,
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) async {
    if (AppEnv.enableMockData) {
      return _fallback.getCategories(
        parentId: parentId,
        isFeatured: isFeatured,
        isTop: isTop,
        forceRefresh: forceRefresh,
        cancelToken: cancelToken,
      );
    }

    final key = CatalogCacheStore.categoryKey(
      parentId: parentId,
      isFeatured: isFeatured,
      isTop: isTop,
    );

    return _cache.getOrLoadCategories(
      key: key,
      forceRefresh: forceRefresh,
      loader: () async {
        final queryParams = <String, dynamic>{
          'parent_id': ?parentId,
          if (isFeatured != null) 'is_featured': isFeatured ? 1 : 0,
          if (isTop != null) 'is_top': isTop ? 1 : 0,
        };

        final response = await _api.get<dynamic>(
          CatalogEndpoints.categories,
          queryParameters: queryParams.isNotEmpty ? queryParams : null,
          options: forceRefresh
              ? Options(headers: {'Cache-Control': 'no-cache'})
              : null,
          cancelToken: cancelToken,
        );
        final data = response.data;
        final rawList = data is Map<String, dynamic> && data['data'] is List
            ? data['data'] as List
            : data is List
            ? data
            : const [];

        return rawList
            .whereType<Map<String, dynamic>>()
            .map((json) => HomeCategoryItem.fromJson(json))
            .toList();
      },
    );
  }

  @override
  Future<List<HomeCategoryItem>> getCategoryAncestors(
    String categoryId, {
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) async {
    if (AppEnv.enableMockData) {
      return _fallback.getCategoryAncestors(
        categoryId,
        forceRefresh: forceRefresh,
        cancelToken: cancelToken,
      );
    }

    return _cache.getOrLoadAncestors(
      categoryId: categoryId,
      forceRefresh: forceRefresh,
      loader: () async {
        final response = await _api.get<dynamic>(
          CatalogEndpoints.categoryAncestors(categoryId),
          options: forceRefresh
              ? Options(headers: {'Cache-Control': 'no-cache'})
              : null,
          cancelToken: cancelToken,
        );
        final data = response.data;
        final rawList = data is Map<String, dynamic> && data['data'] is List
            ? data['data'] as List
            : data is List
            ? data
            : const [];

        return rawList
            .whereType<Map<String, dynamic>>()
            .map((json) => HomeCategoryItem.fromJson(json))
            .toList();
      },
    );
  }

  @override
  Future<List<BrandFacetItem>> getBrands({
    String? search,
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) async {
    if (AppEnv.enableMockData) {
      return _fallback.getBrands(
        search: search,
        forceRefresh: forceRefresh,
        cancelToken: cancelToken,
      );
    }

    return _cache.getOrLoadBrands(
      search: search,
      forceRefresh: forceRefresh,
      loader: () async {
        final q = search?.trim();
        final response = await _api.get<dynamic>(
          CatalogEndpoints.brands,
          queryParameters: (q != null && q.isNotEmpty) ? {'search': q} : null,
          options: forceRefresh
              ? Options(headers: {'Cache-Control': 'no-cache'})
              : null,
          cancelToken: cancelToken,
        );
        final data = response.data;
        final rawList = data is Map<String, dynamic> && data['data'] is List
            ? data['data'] as List
            : data is List
            ? data
            : const [];

        return rawList
            .whereType<Map<String, dynamic>>()
            .map(
              (json) => BrandFacetItem.fromJson({
                ...json,
                'doc_count': json['doc_count'] ?? json['products_count'] ?? 0,
              }),
            )
            .toList();
      },
    );
  }

  @override
  Future<PaginatedCollectionsResult> getCollections({
    String? search,
    int page = 1,
    int perPage = 10,
    CancelToken? cancelToken,
  }) async {
    if (AppEnv.enableMockData) {
      return _fallback.getCollections(
        search: search,
        page: page,
        perPage: perPage,
        cancelToken: cancelToken,
      );
    }

    final q = search?.trim();
    final response = await _api.get<dynamic>(
      CatalogEndpoints.collections,
      queryParameters: {
        'page': page,
        'per_page': perPage,
        if (q != null && q.isNotEmpty) 'search': q,
      },
      cancelToken: cancelToken,
    );

    final data = response.data;
    if (data is Map<String, dynamic>) {
      return PaginatedCollectionsResult.fromJson(data);
    }

    throw const FormatException('Invalid collections response format');
  }

  @override
  Future<ProductCollectionDetailsResult> getCollectionDetails(
    String slug, {
    int page = 1,
    int perPage = 12,
    CancelToken? cancelToken,
  }) async {
    if (AppEnv.enableMockData) {
      return _fallback.getCollectionDetails(
        slug,
        page: page,
        perPage: perPage,
        cancelToken: cancelToken,
      );
    }

    final response = await _api.get<dynamic>(
      CatalogEndpoints.collectionDetails(slug),
      queryParameters: {'page': page, 'per_page': perPage},
      cancelToken: cancelToken,
    );

    final data = response.data;
    if (data is Map<String, dynamic>) {
      return ProductCollectionDetailsResult.fromJson(data);
    }

    throw const FormatException('Invalid collection details response format');
  }

  @override
  void invalidateCache({
    bool categories = true,
    bool brands = true,
    bool facets = true,
  }) {
    if (categories) _cache.invalidateCategories();
    if (brands) _cache.invalidateBrands();
    if (facets) _cache.invalidateFacets();
  }
}

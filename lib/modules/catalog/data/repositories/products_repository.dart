import 'package:dio/dio.dart';
import 'package:rwnaqk_frontend/modules/catalog/controllers/products_listing_service.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/filter_facets_model.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/product_collection_item.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/product_review.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_category_item.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_product_item.dart';

/// عقد المستودع الخاص ببيانات المنتجات والكتالوج.
///
/// هذا العقد مستقل تماماً عن GetX ولا يحتوي على أي Rx Types أو Widgets،
/// مما يسمح بإعادة استخدامه لاحقاً مع Riverpod أو BLoC أو أي مدير حالة آخر.
abstract class IProductsRepository {
  /// جلب قائمة المنتجات مع دعم الترتيب والفلاتر وإلغاء الطلب عبر CancelToken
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
  });

  /// جلب قائمة المنتجات مع فاسيتس الفلترة الديناميكية بصيغة الـ Envelope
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
  });

  /// جلب منتج محدد بالمعرف
  Future<HomeProductItem?> getProductById(String id);

  /// جلب مراجعات منتج محدد
  Future<List<ProductReview>> getProductReviews(
    String productId, {
    dynamic rawReviews,
  });

  /// إضافة مراجعة وتقييم لمنتج محدد
  Future<void> addProductReview({
    required String productId,
    required double rating,
    required String comment,
  });

  /// البحث عن المنتجات مع دعم إلغاء الطلب عبر CancelToken
  Future<List<HomeProductItem>> searchProducts(
    String query, {
    CancelToken? cancelToken,
  });

  /// جلب قائمة الفئات مع دعم إلغاء الطلب عبر CancelToken والكاش
  Future<List<HomeCategoryItem>> getCategories({
    String? parentId,
    bool? isFeatured,
    bool? isTop,
    bool forceRefresh = false,
    CancelToken? cancelToken,
  });

  /// جلب سلسلة الآباء لتصنيف محدد من الجذر حتى التصنيف المستهدف
  Future<List<HomeCategoryItem>> getCategoryAncestors(
    String categoryId, {
    bool forceRefresh = false,
    CancelToken? cancelToken,
  });

  /// جلب العلامات التجارية النشطة مع دعم البحث والكاش
  Future<List<BrandFacetItem>> getBrands({
    String? search,
    bool forceRefresh = false,
    CancelToken? cancelToken,
  });

  /// جلب قائمة التشكيلات الموسمية المتاحة مع البحث والترقيم الخادمي
  Future<PaginatedCollectionsResult> getCollections({
    String? search,
    int page = 1,
    int perPage = 10,
    CancelToken? cancelToken,
  });

  /// جلب تفاصيل تشكيلة محددة عبر الـ Slug مع ترقيم مستقل لمنتجاتها
  Future<ProductCollectionDetailsResult> getCollectionDetails(
    String slug, {
    int page = 1,
    int perPage = 12,
    CancelToken? cancelToken,
  });

  /// إبطال كاش الكتالوج يدوياً عند الحاجة
  void invalidateCache({
    bool categories = true,
    bool brands = true,
    bool facets = true,
  });
}

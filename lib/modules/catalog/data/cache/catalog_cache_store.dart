import 'package:rwnaqk_frontend/modules/catalog/controllers/products_listing_service.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/filter_facets_model.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_category_item.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_product_item.dart';

class _CacheEntry<T> {
  _CacheEntry({required this.value, required this.storedAt});

  final T value;
  final DateTime storedAt;

  bool isValid(DateTime now, Duration ttl) => now.difference(storedAt) < ttl;
}

/// مخزن الكاش المحدود للكتالوج (التصنيفات، العلامات التجارية، ونتائج الفلترة/Facets)
///
/// يدمج:
/// - TTL مستقل لكل فئة بيانات مع إمكانية الحقن الزمني للاختبارات.
/// - دمج الطلبات المتزامنة (In-flight Request Coalescing) لمنع تكرار الطلبات.
/// - حماية البيانات الصالحة المخزنة عند فشل الشبكة.
/// - تقييد حجم كاش الـ Envelopes بحد أقصى (LRU) لحماية الذاكرة.
class CatalogCacheStore {
  CatalogCacheStore({
    this.categoriesTtl = const Duration(minutes: 10),
    this.brandsTtl = const Duration(minutes: 15),
    this.envelopesTtl = const Duration(minutes: 2),
    this.productDetailsTtl = const Duration(minutes: 5),
    this.maxEnvelopeEntries = 40,
    this.maxProductDetailsEntries = 30,
    DateTime Function()? clock,
  }) : _now = clock ?? DateTime.now;

  final Duration categoriesTtl;
  final Duration brandsTtl;
  final Duration envelopesTtl;
  final Duration productDetailsTtl;
  final int maxEnvelopeEntries;
  final int maxProductDetailsEntries;
  final DateTime Function() _now;

  final Map<String, _CacheEntry<List<HomeCategoryItem>>> _categories = {};
  final Map<String, Future<List<HomeCategoryItem>>> _inFlightCategories = {};

  final Map<String, _CacheEntry<List<HomeCategoryItem>>> _ancestors = {};
  final Map<String, Future<List<HomeCategoryItem>>> _inFlightAncestors = {};

  final Map<String, _CacheEntry<List<BrandFacetItem>>> _brands = {};
  final Map<String, Future<List<BrandFacetItem>>> _inFlightBrands = {};

  final Map<String, _CacheEntry<ProductsEnvelopeResult>> _envelopes = {};
  final Map<String, Future<ProductsEnvelopeResult>> _inFlightEnvelopes = {};

  final Map<String, _CacheEntry<HomeProductItem?>> _productDetails = {};
  final Map<String, Future<HomeProductItem?>> _inFlightProductDetails = {};

  static String categoryKey({
    String? parentId,
    bool? isFeatured,
    bool? isTop,
  }) =>
      'p:${parentId ?? "root"}|f:${isFeatured ?? "any"}|t:${isTop ?? "any"}';

  static String envelopeKey({
    required int page,
    required int limit,
    required ListingSort sort,
    double? minPrice,
    double? maxPrice,
    String? categoryId,
    List<int>? categoryIds,
    List<int>? brandIds,
    Map<int, List<int>>? attributes,
    bool? inStock,
    double? minDiscount,
    double? maxDiscount,
    required bool skipFacets,
    String? search,
    bool? isFeatured,
    bool? isFlashSale,
    String? categoryFacetsMode,
  }) {
    final sortedCategories = categoryIds == null
        ? const <int>[]
        : (List<int>.from(categoryIds)..sort());
    final sortedBrands = brandIds == null ? const <int>[] : (List<int>.from(brandIds)..sort());
    final attrParts = <String>[];
    if (attributes != null && attributes.isNotEmpty) {
      final sortedKeys = attributes.keys.toList()..sort();
      for (final k in sortedKeys) {
        final vals = List<int>.from(attributes[k] ?? const [])..sort();
        attrParts.add('$k=${vals.join(",")}');
      }
    }

    return [
      'pg:$page',
      'lm:$limit',
      'st:${sort.name}',
      'minp:${minPrice ?? ""}',
      'maxp:${maxPrice ?? ""}',
      'cat:${categoryId ?? ""}',
      'cats:${sortedCategories.join(",")}',
      'br:${sortedBrands.join(",")}',
      'at:${attrParts.join(";")}',
      'stk:${inStock ?? ""}',
      'mind:${minDiscount ?? ""}',
      'maxd:${maxDiscount ?? ""}',
      'sf:$skipFacets',
      'q:${search?.trim() ?? ""}',
      'feat:${isFeatured ?? ""}',
      'fs:${isFlashSale ?? ""}',
      'cfm:${categoryFacetsMode ?? ""}',
    ].join('|');
  }

  /// قراءة التصنيفات المخزنة إذا كانت صالحة (تُستخدم للاختبارات أو الفحص المباشر)
  List<HomeCategoryItem>? peekValidCategories(String key) {
    final entry = _categories[key];
    if (entry == null) return null;
    if (!entry.isValid(_now(), categoriesTtl)) return null;
    return entry.value;
  }

  Future<List<HomeCategoryItem>> getOrLoadCategories({
    required String key,
    required Future<List<HomeCategoryItem>> Function() loader,
    bool forceRefresh = false,
  }) async {
    final existing = _categories[key];
    if (!forceRefresh && existing != null && existing.isValid(_now(), categoriesTtl)) {
      return existing.value;
    }

    final inFlight = _inFlightCategories[key];
    if (inFlight != null) {
      return inFlight;
    }

    final future = () async {
      try {
        final data = await loader();
        _categories[key] = _CacheEntry(
          value: List<HomeCategoryItem>.unmodifiable(data),
          storedAt: _now(),
        );
        return _categories[key]!.value;
      } finally {
        _inFlightCategories.remove(key);
      }
    }();

    _inFlightCategories[key] = future;
    return future;
  }

  Future<List<HomeCategoryItem>> getOrLoadAncestors({
    required String categoryId,
    required Future<List<HomeCategoryItem>> Function() loader,
    bool forceRefresh = false,
  }) async {
    final existing = _ancestors[categoryId];
    if (!forceRefresh && existing != null && existing.isValid(_now(), categoriesTtl)) {
      return existing.value;
    }

    final inFlight = _inFlightAncestors[categoryId];
    if (inFlight != null) {
      return inFlight;
    }

    final future = () async {
      try {
        final data = await loader();
        _ancestors[categoryId] = _CacheEntry(
          value: List<HomeCategoryItem>.unmodifiable(data),
          storedAt: _now(),
        );
        return _ancestors[categoryId]!.value;
      } finally {
        _inFlightAncestors.remove(categoryId);
      }
    }();

    _inFlightAncestors[categoryId] = future;
    return future;
  }

  Future<List<BrandFacetItem>> getOrLoadBrands({
    String? search,
    required Future<List<BrandFacetItem>> Function() loader,
    bool forceRefresh = false,
  }) async {
    final q = search?.trim() ?? '';
    final key = 'q:${q.toLowerCase()}';

    // إذا كانت قائمة العلامات الكاملة محملة وصالحة، نفلتر محلياً بدون طلب شبكة جديد
    if (!forceRefresh && q.isNotEmpty) {
      final allEntry = _brands['q:'];
      if (allEntry != null && allEntry.isValid(_now(), brandsTtl)) {
        final lowerQ = q.toLowerCase();
        return allEntry.value
            .where((b) => b.name.toLowerCase().contains(lowerQ))
            .toList();
      }
    }

    final existing = _brands[key];
    if (!forceRefresh && existing != null && existing.isValid(_now(), brandsTtl)) {
      return existing.value;
    }

    final inFlight = _inFlightBrands[key];
    if (inFlight != null) {
      return inFlight;
    }

    final future = () async {
      try {
        final data = await loader();
        _brands[key] = _CacheEntry(
          value: List<BrandFacetItem>.unmodifiable(data),
          storedAt: _now(),
        );
        return _brands[key]!.value;
      } finally {
        _inFlightBrands.remove(key);
      }
    }();

    _inFlightBrands[key] = future;
    return future;
  }

  /// قراءة نتيجة الفلترة المخزنة إذا كانت صالحة مع تحديث موضعها في LRU
  ProductsEnvelopeResult? peekValidEnvelope(String key) {
    final existing = _envelopes[key];
    if (existing == null || !existing.isValid(_now(), envelopesTtl)) {
      return null;
    }
    // LRU touch
    _envelopes.remove(key);
    _envelopes[key] = existing;
    return existing.value;
  }

  /// حفظ نتيجة فلترة مباشرة في الكاش مع احترام حد الـ LRU
  void putEnvelope(String key, ProductsEnvelopeResult data) {
    if (_envelopes.length >= maxEnvelopeEntries && !_envelopes.containsKey(key)) {
      _envelopes.remove(_envelopes.keys.first);
    }
    _envelopes.remove(key);
    _envelopes[key] = _CacheEntry(value: data, storedAt: _now());
  }

  Future<ProductsEnvelopeResult> getOrLoadEnvelope({
    required String key,
    required Future<ProductsEnvelopeResult> Function() loader,
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh) {
      final cached = peekValidEnvelope(key);
      if (cached != null) {
        return cached;
      }
    }

    final inFlight = _inFlightEnvelopes[key];
    if (inFlight != null) {
      return inFlight;
    }

    final future = () async {
      try {
        final data = await loader();
        putEnvelope(key, data);
        return data;
      } finally {
        _inFlightEnvelopes.remove(key);
      }
    }();

    _inFlightEnvelopes[key] = future;
    return future;
  }

  void invalidateCategories() {
    _categories.clear();
    _ancestors.clear();
  }

  void invalidateBrands() {
    _brands.clear();
  }

  void invalidateFacets() {
    _envelopes.clear();
  }

  Future<HomeProductItem?> getOrLoadProductDetails({
    required String id,
    required Future<HomeProductItem?> Function() loader,
    bool forceRefresh = false,
  }) async {
    final key = id.trim();
    if (!forceRefresh) {
      final existing = _productDetails[key];
      if (existing != null && existing.isValid(_now(), productDetailsTtl)) {
        _productDetails.remove(key);
        _productDetails[key] = existing;
        return existing.value;
      }
    }

    final inFlight = _inFlightProductDetails[key];
    if (inFlight != null) {
      return inFlight;
    }

    final future = () async {
      try {
        final data = await loader();
        if (data != null) {
          if (_productDetails.length >= maxProductDetailsEntries &&
              !_productDetails.containsKey(key)) {
            _productDetails.remove(_productDetails.keys.first);
          }
          _productDetails.remove(key);
          _productDetails[key] = _CacheEntry(value: data, storedAt: _now());
        }
        return data;
      } finally {
        _inFlightProductDetails.remove(key);
      }
    }();

    _inFlightProductDetails[key] = future;
    return future;
  }

  void invalidateProductDetails([String? id]) {
    if (id != null) {
      _productDetails.remove(id.trim());
    } else {
      _productDetails.clear();
    }
  }

  void invalidateAll() {
    invalidateCategories();
    invalidateBrands();
    invalidateFacets();
    invalidateProductDetails();
  }
}

import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:rwnaqk_frontend/core/network/api_client.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/product_collection_item.dart';
import 'package:rwnaqk_frontend/modules/home/data/home_local_cache.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_banner_item.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_category_item.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_product_item.dart';

/// كائن حمولة بيانات الشاشة الرئيسية المجمعة (Composite Payload)
class HomeBootstrapPayload {
  final List<HomeBannerItem> banners;
  final Map<String, List<HomeBannerItem>> bannerPlacements;
  final List<HomeCategoryItem> categories;
  final List<ProductCollectionItem> collections;
  final List<HomeProductItem> newItems;
  final List<HomeProductItem> popularItems;
  final List<HomeProductItem> topProducts;
  final List<HomeProductItem> flashSale;
  final List<HomeProductItem> justForYou;

  const HomeBootstrapPayload({
    this.banners = const [],
    this.bannerPlacements = const {},
    this.categories = const [],
    this.collections = const [],
    this.newItems = const [],
    this.popularItems = const [],
    this.topProducts = const [],
    this.flashSale = const [],
    this.justForYou = const [],
  });

  factory HomeBootstrapPayload.fromJson(Map<String, dynamic> json) {
    final banners = (json['banners'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(HomeBannerItem.fromJson)
        .toList();

    final bannerPlacements = <String, List<HomeBannerItem>>{};
    final rawPlacements = json['banner_placements'];
    if (rawPlacements is Map<String, dynamic>) {
      rawPlacements.forEach((key, value) {
        if (value is List) {
          bannerPlacements[key] = value
              .whereType<Map<String, dynamic>>()
              .map(HomeBannerItem.fromJson)
              .toList();
        }
      });
    }

    final categories = (json['categories'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(HomeCategoryItem.fromJson)
        .toList();

    final collections = (json['collections'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(ProductCollectionItem.fromJson)
        .toList();

    final newItems = (json['new_items'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(HomeProductItem.fromJson)
        .toList();

    final popularItems = (json['popular_items'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(HomeProductItem.fromJson)
        .toList();

    final topProducts = (json['top_products'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(HomeProductItem.fromJson)
        .toList();

    final flashSale = (json['flash_sale'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(HomeProductItem.fromJson)
        .toList();

    final justForYou = (json['just_for_you'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(HomeProductItem.fromJson)
        .toList();

    return HomeBootstrapPayload(
      banners: banners,
      bannerPlacements: bannerPlacements,
      categories: categories,
      collections: collections,
      newItems: newItems,
      popularItems: popularItems,
      topProducts: topProducts,
      flashSale: flashSale,
      justForYou: justForYou,
    );
  }
}

class HomeService {
  final HomeLocalCache _localCache;
  final Map<String, ({DateTime expiresAt, List<HomeBannerItem> items})>
  _placementCache = {};
  final Map<String, Future<List<HomeBannerItem>>> _inFlightPlacements = {};

  static const Duration _placementCacheTtl = Duration(minutes: 5);

  HomeService({HomeLocalCache? localCache})
    : _localCache = localCache ?? HomeLocalCache();

  void clearBannerCache() {
    _placementCache.clear();
  }

  /// قراءة بيانات الرئيسية المخزنة محلياً لعرضها فوراً قبل انتهاء طلب الشبكة.
  Future<HomeBootstrapPayload?> getCachedBootstrap() {
    return _localCache.getCachedPayload();
  }

  /// جلب بيانات الشاشة الرئيسية كاملة مع دعم HTTP ETag والتخزين المؤقت المحلي
  Future<HomeBootstrapPayload?> fetchHomeBootstrap(
    ApiClient apiClient, {
    CancelToken? cancelToken,
    bool isRefresh = false,
    void Function(HomeBootstrapPayload)? onCached,
  }) async {
    final cachedPayload = await _localCache.getCachedPayload();
    if (cancelToken?.isCancelled ?? false) return null;
    if (cachedPayload != null && !isRefresh) onCached?.call(cachedPayload);
    final savedEtag = cachedPayload != null && !isRefresh
        ? await _localCache.getEtag()
        : null;

    try {
      final headers = <String, dynamic>{};
      if (isRefresh) {
        headers['Cache-Control'] = 'no-cache';
      } else if (savedEtag != null && savedEtag.isNotEmpty) {
        headers['If-None-Match'] = savedEtag;
      }

      final response = await apiClient.get<dynamic>(
        '/api/v1/home/bootstrap',
        options: Options(
          headers: headers,
          validateStatus: (status) =>
              status != null &&
              ((status >= 200 && status < 300) || status == 304),
        ),
        cancelToken: cancelToken,
      );

      // الحالة الأولى: الخادم أعاد 304 Not Modified (البيانات لم تتغير)
      if (response.statusCode == 304) {
        if (cachedPayload == null) {
          throw StateError('Unexpected 304 without a cached home payload');
        }
        debugPrint(
          '[HomeService] Received 304 Not Modified. Utilizing local cached bootstrap.',
        );
        return cachedPayload;
      }

      // الحالة الثانية: الخادم أعاد 200 OK (بيانات جديدة أو محدثة)
      final data = response.data;
      final rawData = data is String ? jsonDecode(data) : data;

      if (rawData is Map<String, dynamic> &&
          rawData['data'] is Map<String, dynamic>) {
        final payloadMap = rawData['data'] as Map<String, dynamic>;
        final newEtag = response.headers.value('etag');
        final payload = HomeBootstrapPayload.fromJson(payloadMap);
        if (cancelToken?.isCancelled ?? false) return null;

        // حفظ البيانات الطازجة والـ ETag محلياً
        await _localCache.saveBootstrap(etag: newEtag, rawData: payloadMap);

        return payload;
      }

      return cachedPayload;
    } catch (e) {
      debugPrint('[HomeService] Composite bootstrap fetch error: $e');

      // عند فشل الشبكة أو انقطاع الإنترنت: نخدم البيانات المحلية المحفوظة للمستخدم بسلاسة
      if (cachedPayload != null) {
        debugPrint(
          '[HomeService] Serving local cached bootstrap data due to network error.',
        );
        return cachedPayload;
      }

      return null;
    }
  }

  /// جلب البانرات الإعلانية المباشرة من خادم Laravel API (مع دعم موضع الظهور والكاش ومنع تكرار الطلبات المتزامنة)
  Future<List<HomeBannerItem>> fetchBanners(
    ApiClient apiClient, {
    String? placement,
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) async {
    final cacheKey = placement ?? '__all__';
    if (!forceRefresh) {
      final cached = _placementCache[cacheKey];
      if (cached != null && cached.expiresAt.isAfter(DateTime.now())) {
        return cached.items;
      }
    }

    final existing = _inFlightPlacements[cacheKey];
    if (existing != null) {
      return existing;
    }

    final future = () async {
      try {
        final response = await apiClient.get<dynamic>(
          '/api/v1/banners',
          queryParameters: placement != null ? {'placement': placement} : null,
          options: forceRefresh
              ? Options(headers: {'Cache-Control': 'no-cache'})
              : null,
          cancelToken: cancelToken,
        );
        final data = response.data;
        if (data is Map<String, dynamic> && data['data'] is List) {
          final items = (data['data'] as List)
              .whereType<Map<String, dynamic>>()
              .map(HomeBannerItem.fromJson)
              .toList();
          _placementCache[cacheKey] = (
            expiresAt: DateTime.now().add(_placementCacheTtl),
            items: items,
          );
          return items;
        }
        return const <HomeBannerItem>[];
      } catch (e) {
        debugPrint('[HomeService] Error fetching banners from API: $e');
        return const <HomeBannerItem>[];
      } finally {
        _inFlightPlacements.remove(cacheKey);
      }
    }();

    _inFlightPlacements[cacheKey] = future;
    return future;
  }
}

import 'dart:collection';

import 'package:dio/dio.dart';
import 'package:rwnaqk_frontend/core/constants/app_env.dart';
import 'package:rwnaqk_frontend/core/network/api_client.dart';
import 'package:rwnaqk_frontend/core/services/firebase/firebase_remote_config_service.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/catalog_endpoints.dart';
import 'package:rwnaqk_frontend/modules/search/models/search_suggestion_item.dart';
import 'package:rwnaqk_frontend/modules/search/utils/arabic_normalizer.dart';

class _CachedSuggestionEntry<T> {
  const _CachedSuggestionEntry({required this.items, required this.expiresAt});

  final List<T> items;
  final DateTime expiresAt;
}

/// مصدر بيانات اقتراحات البحث الديناميكية من الخادم.
abstract class ISearchSuggestionsDataSource {
  Future<List<String>> fetchSuggestions({
    String? query,
    int limit = 10,
    CancelToken? cancelToken,
  });

  Future<List<SearchSuggestionItem>> fetchStructuredSuggestions({
    String? query,
    int limit = 10,
    CancelToken? cancelToken,
  });
}

/// تطبيق مصدر اقتراحات البحث المتصل بنقطة `/api/v1/products/suggestions`
/// مع كاش LRU محدود في الذاكرة وعزل تام بين `legacy` و`structured` وحد أدنى لطول النص.
class ApiSearchSuggestionsDataSource implements ISearchSuggestionsDataSource {
  ApiSearchSuggestionsDataSource({
    required ApiClient apiClient,
    this.maxCacheEntries = 50,
    this.cacheTtl = const Duration(minutes: 3),
    DateTime Function()? clock,
  }) : _api = apiClient,
       _clock = clock ?? DateTime.now;

  static const int minQueryLength = 2;

  final ApiClient _api;
  final int maxCacheEntries;
  final Duration cacheTtl;
  final DateTime Function() _clock;
  final LinkedHashMap<String, _CachedSuggestionEntry<Object>> _cache =
      LinkedHashMap<String, _CachedSuggestionEntry<Object>>();

  static String normalizeCacheKey(
    String? query,
    int limit, {
    String format = 'legacy',
  }) {
    final normalized = ArabicNormalizer.normalize(query);
    final safeFormat = format == 'structured' ? 'structured' : 'legacy';
    return '$safeFormat::$limit::$normalized';
  }

  void clearCache() => _cache.clear();

  List<T>? _readCache<T extends Object>(String key) {
    final entry = _cache.remove(key);
    if (entry == null) return null;
    if (_clock().isAfter(entry.expiresAt)) {
      return null;
    }
    // Re-insert to mark as most recently used (LRU).
    _cache[key] = entry;
    if (entry.items is List<T>) {
      return entry.items as List<T>;
    }
    return null;
  }

  void _writeCache<T extends Object>(String key, List<T> items) {
    if (maxCacheEntries <= 0) return;
    _cache.remove(key);
    while (_cache.length >= maxCacheEntries) {
      _cache.remove(_cache.keys.first);
    }
    _cache[key] = _CachedSuggestionEntry<Object>(
      items: List<T>.unmodifiable(items),
      expiresAt: _clock().add(cacheTtl),
    );
  }

  @override
  Future<List<String>> fetchSuggestions({
    String? query,
    int limit = 10,
    CancelToken? cancelToken,
  }) async {
    final rc = FirebaseRemoteConfigService.instance.current;
    if (AppEnv.enableMockData || !rc.searchRemoteSuggestionsEnabled) {
      return const [];
    }

    final effectiveMinLen = rc.searchMinQueryLength > minQueryLength
        ? rc.searchMinQueryLength
        : minQueryLength;
    final q = query?.trim();
    if (q != null && q.isNotEmpty && q.length < effectiveMinLen) {
      return const [];
    }

    final effectiveLimit = limit == 10 ? rc.searchSuggestionsLimit : limit;
    final cacheKey = normalizeCacheKey(q, effectiveLimit, format: 'legacy');
    final cached = _readCache<String>(cacheKey);
    if (cached != null) {
      return cached;
    }

    try {
      final response = await _api.get<dynamic>(
        CatalogEndpoints.productSuggestions,
        queryParameters: <String, dynamic>{
          'limit': effectiveLimit,
          if (q != null && q.isNotEmpty) 'q': q,
        },
        cancelToken: cancelToken,
      );

      final raw = response.data;
      List<String> items = const [];
      if (raw is Map<String, dynamic> && raw['data'] is List) {
        items = (raw['data'] as List)
            .map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toList(growable: false);
      } else if (raw is List) {
        items = raw
            .map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toList(growable: false);
      }

      _writeCache<String>(cacheKey, items);
      return items;
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) rethrow;
      return const [];
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<List<SearchSuggestionItem>> fetchStructuredSuggestions({
    String? query,
    int limit = 10,
    CancelToken? cancelToken,
  }) async {
    final rc = FirebaseRemoteConfigService.instance.current;
    if (AppEnv.enableMockData || !rc.searchRemoteSuggestionsEnabled) {
      return const [];
    }

    final effectiveMinLen = rc.searchMinQueryLength > minQueryLength
        ? rc.searchMinQueryLength
        : minQueryLength;
    final q = query?.trim();
    if (q != null && q.isNotEmpty && q.length < effectiveMinLen) {
      return const [];
    }

    final effectiveLimit = limit == 10 ? rc.searchSuggestionsLimit : limit;
    final cacheKey = normalizeCacheKey(q, effectiveLimit, format: 'structured');
    final cached = _readCache<SearchSuggestionItem>(cacheKey);
    if (cached != null) {
      return cached;
    }

    try {
      final response = await _api.get<dynamic>(
        CatalogEndpoints.productSuggestions,
        queryParameters: <String, dynamic>{
          'limit': effectiveLimit,
          'format': 'structured',
          if (q != null && q.isNotEmpty) 'q': q,
        },
        cancelToken: cancelToken,
      );

      final raw = response.data;
      final list = raw is Map<String, dynamic> && raw['data'] is List
          ? raw['data'] as List
          : (raw is List ? raw : const []);

      final seen = <String>{};
      final items = <SearchSuggestionItem>[];
      for (final entry in list) {
        final parsed = SearchSuggestionItem.tryParse(entry);
        if (parsed != null && seen.add(parsed.dedupeKey)) {
          items.add(parsed);
        }
      }

      _writeCache<SearchSuggestionItem>(cacheKey, items);
      return items;
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) rethrow;
      return const [];
    } catch (_) {
      return const [];
    }
  }
}

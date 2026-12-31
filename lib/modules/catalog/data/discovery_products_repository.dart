import 'package:dio/dio.dart';
import 'package:rwnaqk_frontend/core/network/api_client.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/catalog_endpoints.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_product_item.dart';

enum DiscoveryPageStatus {
  ok,
  disabled,
  sessionExpired,
  invalidCursor,
  sessionNotFound,
}

class DiscoveryPageResult {
  const DiscoveryPageResult({
    required this.status,
    this.items = const [],
    this.discoverySessionId,
    this.nextCursor,
    this.hasMore = false,
    this.sessionReused = false,
    this.refreshRateLimited = false,
  });

  final DiscoveryPageStatus status;
  final List<HomeProductItem> items;
  final String? discoverySessionId;
  final String? nextCursor;
  final bool hasMore;
  final bool sessionReused;
  final bool refreshRateLimited;

  bool get isOk => status == DiscoveryPageStatus.ok;
}

/// Pure-Dart repository contract for opt-in Hybrid Product Discovery.
/// Kept separate from [IProductsRepository] to avoid breaking existing
/// catalog consumers and test stubs.
abstract class IDiscoveryProductsRepository {
  Future<DiscoveryPageResult> discover({
    int limit = 10,
    String? categoryId,
    int? brandId,
    bool? inStock,
    String? discoverySessionId,
    String? cursor,
    bool refresh = false,
    CancelToken? cancelToken,
  });
}

class DiscoveryProductsRepositoryImpl implements IDiscoveryProductsRepository {
  DiscoveryProductsRepositoryImpl({
    required ApiClient apiClient,
    Future<String?> Function()? guestTokenLoader,
  })  : _api = apiClient,
        _guestTokenLoader = guestTokenLoader;

  final ApiClient _api;
  final Future<String?> Function()? _guestTokenLoader;

  @override
  Future<DiscoveryPageResult> discover({
    int limit = 10,
    String? categoryId,
    int? brandId,
    bool? inStock,
    String? discoverySessionId,
    String? cursor,
    bool refresh = false,
    CancelToken? cancelToken,
  }) async {
    final queryParams = <String, dynamic>{
      'limit': limit,
      if (categoryId != null && categoryId.isNotEmpty)
        'category_id': categoryId,
      if (brandId != null && brandId > 0) 'brand_id': brandId,
      if (inStock == true) 'in_stock': 1,
      if (discoverySessionId != null && discoverySessionId.isNotEmpty)
        'discovery_session_id': discoverySessionId,
      if (cursor != null && cursor.isNotEmpty) 'cursor': cursor,
      if (refresh) 'refresh': 1,
    };

    try {
      Options? options;
      final guestToken = _guestTokenLoader != null
          ? await _guestTokenLoader()
          : null;
      if (guestToken != null && guestToken.isNotEmpty) {
        options = Options(headers: {'X-Guest-Token': guestToken});
      }

      final response = await _api.get<dynamic>(
        CatalogEndpoints.productsDiscover,
        queryParameters: queryParams,
        options: options,
        cancelToken: cancelToken,
      );

      final code = response.statusCode ?? 0;
      final body = response.data;
      if (code == 503) {
        return const DiscoveryPageResult(status: DiscoveryPageStatus.disabled);
      }
      if (code == 410) {
        return DiscoveryPageResult(
          status: DiscoveryPageStatus.sessionExpired,
          discoverySessionId: discoverySessionId,
        );
      }
      if (code == 400) {
        return DiscoveryPageResult(
          status: DiscoveryPageStatus.invalidCursor,
          discoverySessionId: discoverySessionId,
        );
      }
      if (code == 404) {
        return DiscoveryPageResult(
          status: DiscoveryPageStatus.sessionNotFound,
          discoverySessionId: discoverySessionId,
        );
      }

      if (body is! Map) {
        return const DiscoveryPageResult(status: DiscoveryPageStatus.disabled);
      }

      final rawItems = body['data'] is List ? body['data'] as List : const [];
      final items = rawItems
          .whereType<Map>()
          .map(
            (e) => HomeProductItem.fromJson(
              e is Map<String, dynamic> ? e : Map<String, dynamic>.from(e),
            ),
          )
          .toList(growable: false);

      final meta = body['meta'] is Map ? body['meta'] as Map : const {};
      return DiscoveryPageResult(
        status: DiscoveryPageStatus.ok,
        items: items,
        discoverySessionId: meta['discovery_session_id']?.toString(),
        nextCursor: meta['next_cursor']?.toString(),
        hasMore: meta['has_more'] == true,
        sessionReused: meta['session_reused'] == true,
        refreshRateLimited: meta['refresh_rate_limited'] == true,
      );
    } on DioException catch (e) {
      if (e.type == DioExceptionType.cancel) rethrow;
      final code = e.response?.statusCode ?? 0;
      if (code == 503) {
        return const DiscoveryPageResult(status: DiscoveryPageStatus.disabled);
      }
      if (code == 410) {
        return DiscoveryPageResult(
          status: DiscoveryPageStatus.sessionExpired,
          discoverySessionId: discoverySessionId,
        );
      }
      if (code == 400) {
        return DiscoveryPageResult(
          status: DiscoveryPageStatus.invalidCursor,
          discoverySessionId: discoverySessionId,
        );
      }
      if (code == 404) {
        return DiscoveryPageResult(
          status: DiscoveryPageStatus.sessionNotFound,
          discoverySessionId: discoverySessionId,
        );
      }
      rethrow;
    }
  }
}

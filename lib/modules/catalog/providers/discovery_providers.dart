import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/di/core_providers.dart';
import 'package:rwnaqk_frontend/core/services/firebase/firebase_providers.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/catalog_endpoints.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/discovery_event_batch_queue.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/discovery_event_flusher.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/discovery_products_repository.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/discovery_session_state.dart';
import 'package:rwnaqk_frontend/modules/wishlist/data/guest_token_storage.dart';

/// Firebase Remote Config gate for calling GET /api/v1/products/discover.
/// Always defaults safely to `false` when Remote Config is absent or unreachable.
/// Server-side Laravel flags and ProductDiscoveryGate remain strictly authoritative.
final discoveryEnabledProvider = Provider<bool>((ref) {
  final value = ref.watch(
    remoteConfigProvider.select((c) => c.productDiscoveryEnabled),
  );
  if (kDebugMode) {
    debugPrint('[DiscoveryConfig] product_discovery_enabled=$value');
  }
  return value;
});

/// Firebase Remote Config gate for recording discovery client telemetry batches.
/// Always defaults safely to `false`. HTTP 503 (`disabled`) from Laravel always
/// pauses flushing regardless of Remote Config.
final discoveryTelemetryEnabledProvider = Provider<bool>((ref) {
  final value = ref.watch(
    remoteConfigProvider.select((c) => c.productDiscoveryTelemetryEnabled),
  );
  if (kDebugMode) {
    debugPrint('[DiscoveryConfig] product_discovery_telemetry_enabled=$value');
  }
  return value;
});

/// App-wide server cohort access flag (`true` until the backend reports
/// `meta.discovery_enabled: false` or `HTTP 503 disabled` for this actor).
/// Automatically resets to `true` whenever account identity or Remote Config changes.
class ServerDiscoveryAccessNotifier extends Notifier<bool> {
  @override
  bool build() {
    ref.watch(authSessionProvider.select((s) => s.customerId));
    ref.watch(discoveryEnabledProvider);
    return true;
  }

  void markDisabled() {
    if (state) {
      state = false;
    }
  }

  void reset() {
    if (!state) {
      state = true;
    }
  }
}

final serverDiscoveryAccessProvider =
    NotifierProvider<ServerDiscoveryAccessNotifier, bool>(
  ServerDiscoveryAccessNotifier.new,
);

/// Repository provider for opt-in Hybrid Product Discovery.
final discoveryProductsRepositoryProvider =
    Provider<IDiscoveryProductsRepository>((ref) {
  return DiscoveryProductsRepositoryImpl(
    apiClient: ref.watch(apiClientProvider),
    guestTokenLoader: () async {
      final session = ref.read(authSessionProvider);
      if (session.isAuthenticated) return null;
      return GuestTokenStorage.getGuestToken();
    },
  );
});

/// Singleton bounded batch queue for product discovery interactions.
///
/// Disabled by default (`enabled: false`) until server-side processing is
/// approved for rollout. Automatically clears buffered/in-flight events when
/// the authenticated account changes or logs out.
final discoveryEventQueueProvider = Provider<DiscoveryEventBatchQueue>((ref) {
  final enabled =
      ref.watch(discoveryTelemetryEnabledProvider) &&
      ref.watch(serverDiscoveryAccessProvider);
  final queue = DiscoveryEventBatchQueue(enabled: enabled);

  ref.listen(authSessionProvider, (previous, next) {
    final nextScope = next.customerId != null && next.customerId!.isNotEmpty
        ? 'customer:${next.customerId}'
        : 'guest';
    queue.clearForIdentityChange(nextScope);
  });

  final initialSession = ref.read(authSessionProvider);
  final initialScope =
      initialSession.customerId != null && initialSession.customerId!.isNotEmpty
          ? 'customer:${initialSession.customerId}'
          : 'guest';
  queue.clearForIdentityChange(initialScope);

  return queue;
});

/// Opt-out state loaded from GET/PUT /api/v1/customer/privacy/personalization.
class DiscoveryPrivacyState {
  const DiscoveryPrivacyState({
    this.isOptedOut = false,
    this.privacyEpoch = 1,
    this.isLoading = false,
    this.isSaving = false,
    this.errorMessage,
  });

  final bool isOptedOut;
  final int privacyEpoch;
  final bool isLoading;
  final bool isSaving;
  final String? errorMessage;

  DiscoveryPrivacyState copyWith({
    bool? isOptedOut,
    int? privacyEpoch,
    bool? isLoading,
    bool? isSaving,
    String? Function()? errorMessage,
  }) {
    return DiscoveryPrivacyState(
      isOptedOut: isOptedOut ?? this.isOptedOut,
      privacyEpoch: privacyEpoch ?? this.privacyEpoch,
      isLoading: isLoading ?? this.isLoading,
      isSaving: isSaving ?? this.isSaving,
      errorMessage: errorMessage != null ? errorMessage() : this.errorMessage,
    );
  }
}

class DiscoveryPrivacyNotifier extends Notifier<DiscoveryPrivacyState> {
  @override
  DiscoveryPrivacyState build() {
    return const DiscoveryPrivacyState();
  }

  Future<void> loadStatus() async {
    final session = ref.read(authSessionProvider);
    if (!session.isAuthenticated || session.isGuest) {
      state = const DiscoveryPrivacyState();
      return;
    }

    state = state.copyWith(isLoading: true, errorMessage: () => null);
    try {
      final api = ref.read(apiClientProvider);
      final response = await api.get(
        CatalogEndpoints.customerPrivacyPersonalization,
      );
      final data = response.data;
      final optedOut = data is Map && data['personalization_opt_out'] == true;
      final rawEpoch = data is Map ? data['privacy_epoch'] : null;
      final epoch = rawEpoch is int && rawEpoch > 0 ? rawEpoch : state.privacyEpoch;
      if (!ref.mounted) return;
      ref.read(discoveryEventQueueProvider).updatePrivacyState(
            isOptedOut: optedOut,
            privacyEpoch: epoch,
          );
      state = state.copyWith(
        isOptedOut: optedOut,
        privacyEpoch: epoch,
        isLoading: false,
      );
    } catch (_) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isLoading: false,
        errorMessage: () => 'تعذّر تحميل إعداد التخصيص حالياً.',
      );
    }
  }

  Future<bool> setOptOut(bool optOut) async {
    // Customer-facing personalization opt-out is disabled; personalization stays enabled.
    return false;
  }
}

final discoveryPrivacyProvider =
    NotifierProvider<DiscoveryPrivacyNotifier, DiscoveryPrivacyState>(
  DiscoveryPrivacyNotifier.new,
);

/// Riverpod notifier holding the active opt-in DiscoverySessionState.
class DiscoverySessionNotifier extends Notifier<DiscoverySessionState> {
  @override
  DiscoverySessionState build() {
    ref.listen(authSessionProvider, (_, _) {
      state = state.beginFreshSession();
    });
    ref.listen<bool>(discoveryEnabledProvider, (prev, next) {
      if (prev != next) {
        state = state.beginFreshSession();
      }
    });
    return const DiscoverySessionState();
  }

  void reset() {
    state = state.beginFreshSession();
  }

  void applyFirstPage({
    required int responseSeq,
    required String sessionId,
    required List<int> productIds,
    required String? nextCursor,
    required bool hasMore,
  }) {
    state = state.applyFirstPage(
      responseSeq: responseSeq,
      newSessionId: sessionId,
      pageProductIds: productIds,
      newNextCursor: nextCursor,
      newHasMore: hasMore,
    );
  }

  void appendPage({
    required int responseSeq,
    required String sessionId,
    required List<int> productIds,
    required String? nextCursor,
    required bool hasMore,
  }) {
    state = state.appendCursorPage(
      responseSeq: responseSeq,
      responseSessionId: sessionId,
      pageProductIds: productIds,
      newNextCursor: nextCursor,
      newHasMore: hasMore,
    );
  }
}

final discoverySessionProvider =
    NotifierProvider<DiscoverySessionNotifier, DiscoverySessionState>(
  DiscoverySessionNotifier.new,
);

/// Best-effort periodic flusher wrapping [discoveryEventQueueProvider].
///
/// Automatically starts its 45s periodic timer when telemetry is enabled,
/// attaches `X-Guest-Token` ONLY for unauthenticated guest sessions (never logs
/// tokens or PII), and recreates cleanly whenever identity or flag changes.
final discoveryEventFlusherProvider = Provider<DiscoveryEventFlusher>((ref) {
  final queue = ref.watch(discoveryEventQueueProvider);
  final api = ref.watch(apiClientProvider);
  final isAuthenticated = ref.watch(
    authSessionProvider.select((s) => s.isAuthenticated),
  );

  final flusher = DiscoveryEventFlusher(
    queue: queue,
    onServerDisabled: () {
      ref.read(serverDiscoveryAccessProvider.notifier).markDisabled();
    },
    sendBatch: (path, body) async {
      Options? options;
      if (!isAuthenticated) {
        final guestToken = await GuestTokenStorage.getGuestToken();
        options = Options(headers: {'X-Guest-Token': guestToken});
      }
      if (kDebugMode) {
        debugPrint(
          '[DiscoveryFlusher] POST $path auth=${isAuthenticated ? "customer" : "guest"}',
        );
      }
      return api.post(path, data: body, options: options);
    },
  );

  if (queue.enabled) {
    flusher.start();
  }

  ref.onDispose(flusher.dispose);
  return flusher;
});

/// Immutable client-side state for opt-in Discovery Session cursor pagination.
///
/// Guarantees:
/// - Tracks request sequence numbers so stale responses after filter/context changes are ignored.
/// - Prevents concurrent duplicate load-more calls.
/// - Rejects merging pages from a different discoverySessionId.
/// - Deduplicates product IDs defensively on retry.
class DiscoverySessionState {
  const DiscoverySessionState({
    this.sessionId,
    this.nextCursor,
    this.hasMore = false,
    this.isLoadingMore = false,
    this.requestSeq = 0,
    this.productIds = const [],
  });

  final String? sessionId;
  final String? nextCursor;
  final bool hasMore;
  final bool isLoadingMore;
  final int requestSeq;
  final List<int> productIds;

  /// Start a fresh session (explicit refresh, filter change, sort change, or identity change).
  DiscoverySessionState beginFreshSession() => DiscoverySessionState(
        sessionId: null,
        nextCursor: null,
        hasMore: false,
        isLoadingMore: false,
        requestSeq: requestSeq + 1,
        productIds: const [],
      );

  /// Begin loading the next cursor page if eligible. Returns null if a request is already in flight
  /// or there are no more pages.
  DiscoverySessionState? beginLoadMore() {
    if (isLoadingMore || !hasMore || sessionId == null || nextCursor == null) {
      return null;
    }

    return DiscoverySessionState(
      sessionId: sessionId,
      nextCursor: nextCursor,
      hasMore: hasMore,
      isLoadingMore: true,
      requestSeq: requestSeq,
      productIds: productIds,
    );
  }

  /// Apply a fresh first-page response, ignoring it if [responseSeq] is stale.
  DiscoverySessionState applyFirstPage({
    required int responseSeq,
    required String newSessionId,
    required List<int> pageProductIds,
    required String? newNextCursor,
    required bool newHasMore,
  }) {
    if (responseSeq != requestSeq) {
      return this; // Ignore stale response
    }

    return DiscoverySessionState(
      sessionId: newSessionId,
      nextCursor: newNextCursor,
      hasMore: newHasMore,
      isLoadingMore: false,
      requestSeq: requestSeq,
      productIds: List<int>.unmodifiable(_dedupe(pageProductIds)),
    );
  }

  /// Append a subsequent cursor page only when sequence and sessionId strictly match.
  DiscoverySessionState appendCursorPage({
    required int responseSeq,
    required String responseSessionId,
    required List<int> pageProductIds,
    required String? newNextCursor,
    required bool newHasMore,
  }) {
    if (responseSeq != requestSeq || responseSessionId != sessionId) {
      return this; // Never merge results from different sessions or stale requests
    }

    final seen = Set<int>.from(productIds);
    final merged = List<int>.from(productIds);
    for (final id in pageProductIds) {
      if (seen.add(id)) {
        merged.add(id);
      }
    }

    return DiscoverySessionState(
      sessionId: sessionId,
      nextCursor: newNextCursor,
      hasMore: newHasMore,
      isLoadingMore: false,
      requestSeq: requestSeq,
      productIds: List<int>.unmodifiable(merged),
    );
  }

  /// Reset cleanly on session expiry (410 Gone) without appending a mismatched list.
  DiscoverySessionState handleSessionExpired() => beginFreshSession();

  static List<int> _dedupe(List<int> ids) {
    final seen = <int>{};
    final out = <int>[];
    for (final id in ids) {
      if (seen.add(id)) {
        out.add(id);
      }
    }
    return out;
  }
}

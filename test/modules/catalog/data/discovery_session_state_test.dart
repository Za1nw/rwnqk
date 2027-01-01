import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/discovery_session_state.dart';

void main() {
  test('ignores stale responses and blocks merging different sessions', () {
    var state = const DiscoverySessionState().beginFreshSession();
    final seq1 = state.requestSeq;

    state = state.applyFirstPage(
      responseSeq: seq1,
      newSessionId: 'sess-1',
      pageProductIds: [1, 2, 3],
      newNextCursor: 'cur-1',
      newHasMore: true,
    );
    expect(state.productIds, [1, 2, 3]);

    // Attempting to merge a page from a different session is rejected.
    final rejected = state.appendCursorPage(
      responseSeq: seq1,
      responseSessionId: 'sess-OTHER',
      pageProductIds: [99],
      newNextCursor: 'cur-other',
      newHasMore: false,
    );
    expect(rejected.productIds, [1, 2, 3]);
    expect(rejected.sessionId, 'sess-1');

    // Starting a new query invalidates responses from seq1.
    final fresh = state.beginFreshSession();
    final ignored = fresh.applyFirstPage(
      responseSeq: seq1,
      newSessionId: 'sess-stale',
      pageProductIds: [42],
      newNextCursor: null,
      newHasMore: false,
    );
    expect(ignored.productIds, isEmpty);
    expect(ignored.sessionId, isNull);
  });

  test('prevents concurrent loadMore and deduplicates retried pages', () {
    var state = const DiscoverySessionState().beginFreshSession();
    final seq = state.requestSeq;

    state = state.applyFirstPage(
      responseSeq: seq,
      newSessionId: 'sess-1',
      pageProductIds: [10, 20],
      newNextCursor: 'cur-1',
      newHasMore: true,
    );

    final loading = state.beginLoadMore();
    expect(loading, isNotNull);
    expect(loading!.isLoadingMore, isTrue);

    // Concurrent second call blocked.
    expect(loading.beginLoadMore(), isNull);

    // Overlapping retry deduplicates ID 20.
    final merged = loading.appendCursorPage(
      responseSeq: seq,
      responseSessionId: 'sess-1',
      pageProductIds: [20, 30, 40],
      newNextCursor: null,
      newHasMore: false,
    );
    expect(merged.productIds, [10, 20, 30, 40]);
    expect(merged.hasMore, isFalse);
    expect(merged.isLoadingMore, isFalse);
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/discovery_event_batch_queue.dart';

void main() {
  test('disabled queue drops events and sends nothing', () {
    final queue = DiscoveryEventBatchQueue(enabled: false);

    expect(
      queue.enqueue(productId: 10, type: DiscoveryClientEventType.viewed),
      isFalse,
    );
    expect(queue.takeNextBatchForSend(), isNull);
  });

  test('in-flight batch keeps immutable batchId and events across retries', () {
    var now = DateTime.utc(2026, 12, 29, 12, 0, 0);
    final queue = DiscoveryEventBatchQueue(
      enabled: true,
      maxBatchSize: 2,
      clock: () => now,
    );

    queue.enqueue(productId: 1, type: DiscoveryClientEventType.impression);
    queue.enqueue(productId: 2, type: DiscoveryClientEventType.viewed);
    queue.enqueue(productId: 3, type: DiscoveryClientEventType.engagedView);

    final first = queue.takeNextBatchForSend()!;
    expect(first.events.length, 2);

    final retryDelay = queue.recordBatchFailure(first.batchId);
    expect(retryDelay.inMilliseconds, greaterThanOrEqualTo(5000));

    final retry = queue.takeNextBatchForSend()!;
    expect(retry.batchId, first.batchId);
    expect(
      retry.events.map((e) => e.eventId).toList(),
      first.events.map((e) => e.eventId).toList(),
    );
    expect(retry.attempts, 1);

    queue.markBatchAccepted(retry.batchId);
    final next = queue.takeNextBatchForSend()!;
    expect(next.batchId, isNot(first.batchId));
    expect(next.events.single.productId, 3);
  });

  test('evicts expired events and clears buffer on identity change', () {
    var now = DateTime.utc(2026, 12, 29, 12, 0, 0);
    final queue = DiscoveryEventBatchQueue(
      enabled: true,
      maxBufferedEvents: 2,
      maxEventAge: const Duration(hours: 24),
      clock: () => now,
    );

    queue.clearForIdentityChange('customer:1');
    expect(
      queue.enqueue(productId: 1, type: DiscoveryClientEventType.viewed),
      isTrue,
    );
    expect(
      queue.enqueue(productId: 2, type: DiscoveryClientEventType.viewed),
      isTrue,
    );
    // Over capacity
    expect(
      queue.enqueue(productId: 3, type: DiscoveryClientEventType.viewed),
      isFalse,
    );

    // Switching account clears pending events
    queue.clearForIdentityChange('customer:2');
    expect(queue.bufferedEventCount, 0);

    // Expired event is evicted before batching
    queue.enqueue(productId: 4, type: DiscoveryClientEventType.viewed);
    now = now.add(const Duration(hours: 25));
    expect(queue.takeNextBatchForSend(), isNull);
  });

  test('deduplicates repeated events within the same display session', () {
    final queue = DiscoveryEventBatchQueue(enabled: true);

    expect(
      queue.enqueue(
        productId: 99,
        type: DiscoveryClientEventType.impression,
        dedupSessionKey: 'sess-a',
      ),
      isTrue,
    );
    expect(
      queue.enqueue(
        productId: 99,
        type: DiscoveryClientEventType.impression,
        dedupSessionKey: 'sess-a',
      ),
      isFalse,
    );
    expect(
      queue.enqueue(
        productId: 99,
        type: DiscoveryClientEventType.impression,
        dedupSessionKey: 'sess-b',
      ),
      isTrue,
    );
  });

  test('purges pre-opt-out buffered events, blocks opted-out enqueue, and stamps rotated privacy_epoch', () {
    final queue = DiscoveryEventBatchQueue(enabled: true);
    queue.clearForIdentityChange('customer:42');
    queue.updatePrivacyState(isOptedOut: false, privacyEpoch: 1);

    // Event buffered locally BEFORE opt-out (epoch 1)
    expect(
      queue.enqueue(productId: 101, type: DiscoveryClientEventType.viewed),
      isTrue,
    );
    expect(queue.bufferedEventCount, 1);

    // User opts OUT -> buffer cleared immediately and enqueue blocked while opted out
    queue.updatePrivacyState(isOptedOut: true, privacyEpoch: 2);
    expect(queue.bufferedEventCount, 0);
    expect(queue.takeNextBatchForSend(), isNull);
    expect(
      queue.enqueue(productId: 102, type: DiscoveryClientEventType.engagedView),
      isFalse,
    );

    // User opts BACK IN (epoch 2 preserved) -> new events carry privacy_epoch = 2, pre-opt-out 101 is gone
    queue.updatePrivacyState(isOptedOut: false, privacyEpoch: 2);
    expect(
      queue.enqueue(productId: 103, type: DiscoveryClientEventType.viewed),
      isTrue,
    );

    final batch = queue.takeNextBatchForSend()!;
    expect(batch.events.length, 1);
    expect(batch.events.single.productId, 103);
    expect(batch.events.single.toJson()['privacy_epoch'], 2);
  });
}

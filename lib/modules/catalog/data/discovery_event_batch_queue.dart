import 'dart:math';

import 'package:uuid/uuid.dart';

/// Allowed client-side discovery interaction types (never commercial truth).
enum DiscoveryClientEventType {
  impression('product_impression'),
  viewed('product_viewed'),
  engagedView('product_engaged_view'),
  addedToCart('product_added_to_cart'),
  removedFromCart('product_removed_from_cart');

  const DiscoveryClientEventType(this.wireValue);
  final String wireValue;
}

class DiscoveryEventItem {
  const DiscoveryEventItem({
    required this.eventId,
    required this.productId,
    required this.type,
    required this.occurredAtUtc,
    this.privacyEpoch,
  });

  final String eventId;
  final int productId;
  final DiscoveryClientEventType type;
  final DateTime occurredAtUtc;
  final int? privacyEpoch;

  Map<String, dynamic> toJson() => {
        'event_id': eventId,
        'product_id': productId,
        'type': type.wireValue,
        'occurred_at': occurredAtUtc.toUtc().toIso8601String(),
        if (privacyEpoch != null && privacyEpoch! > 0)
          'privacy_epoch': privacyEpoch,
      };
}

class DiscoveryEventBatch {
  const DiscoveryEventBatch({
    required this.batchId,
    required this.schemaVersion,
    required this.events,
    required this.createdAtUtc,
    this.attempts = 0,
  });

  final String batchId;
  final int schemaVersion;
  final List<DiscoveryEventItem> events;
  final DateTime createdAtUtc;
  final int attempts;

  DiscoveryEventBatch copyWith({int? attempts}) => DiscoveryEventBatch(
        batchId: batchId,
        schemaVersion: schemaVersion,
        events: events,
        createdAtUtc: createdAtUtc,
        attempts: attempts ?? this.attempts,
      );

  Map<String, dynamic> toJson() => {
        'batch_id': batchId,
        'schema_version': schemaVersion,
        'events': events.map((e) => e.toJson()).toList(growable: false),
      };
}

/// Pure-Dart, bounded, non-blocking batch queue for discovery telemetry.
///
/// Guarantees:
/// - Disabled by default ([enabled] = false) until Phase 3 is live.
/// - Bounded to [maxBufferedEvents] (default 200) and [maxEventAge] (default 24h).
/// - Once an event is sealed into a [DiscoveryEventBatch], its [batchId] and
///   membership stay immutable across retries (never re-batched into a new ID).
/// - Calling [clearForIdentityChange] on logout/account switch guarantees
///   events never leak across accounts or guest sessions.
class DiscoveryEventBatchQueue {
  DiscoveryEventBatchQueue({
    this.enabled = false,
    this.maxBatchSize = 25,
    this.maxBufferedEvents = 200,
    this.maxEventAge = const Duration(hours: 24),
    this.baseBackoff = const Duration(seconds: 5),
    this.maxBackoff = const Duration(minutes: 5),
    DateTime Function()? clock,
    Uuid? uuid,
    Random? random,
  })  : _clock = clock ?? (() => DateTime.now().toUtc()),
        _uuid = uuid ?? const Uuid(),
        _random = random ?? Random();

  final bool enabled;
  final int maxBatchSize;
  final int maxBufferedEvents;
  final Duration maxEventAge;
  final Duration baseBackoff;
  final Duration maxBackoff;

  final DateTime Function() _clock;
  final Uuid _uuid;
  final Random _random;

  String? _ownerScope;
  int? _privacyEpoch;
  bool _personalizationOptedOut = false;
  final List<DiscoveryEventItem> _buffer = [];
  DiscoveryEventBatch? _inFlightBatch;
  final Set<String> _sessionDedupKeys = {};

  int? get privacyEpoch => _privacyEpoch;
  bool get personalizationOptedOut => _personalizationOptedOut;

  int get bufferedEventCount =>
      _buffer.length + (_inFlightBatch?.events.length ?? 0);

  bool get hasPendingBatch => _inFlightBatch != null || _buffer.isNotEmpty;

  /// Synchronizes the server-authoritative privacy state and immediately drops
  /// any buffered pre-opt-out events whenever opt-out is active or epoch advances.
  void updatePrivacyState({required bool isOptedOut, int? privacyEpoch}) {
    final epochAdvanced = privacyEpoch != null &&
        _privacyEpoch != null &&
        privacyEpoch > _privacyEpoch!;
    if (isOptedOut || (_personalizationOptedOut != isOptedOut) || epochAdvanced) {
      clearBufferedEvents();
    }
    _personalizationOptedOut = isOptedOut;
    if (privacyEpoch != null && privacyEpoch > 0) {
      _privacyEpoch = privacyEpoch;
    }
  }

  /// Drops all locally buffered and in-flight events without changing identity scope.
  void clearBufferedEvents() {
    _buffer.clear();
    _inFlightBatch = null;
    _sessionDedupKeys.clear();
  }

  /// Clears all buffered/in-flight events when user logs in, logs out, or switches accounts.
  void clearForIdentityChange(String? newOwnerScope) {
    if (_ownerScope != newOwnerScope) {
      clearBufferedEvents();
      _privacyEpoch = null;
      _personalizationOptedOut = false;
      _ownerScope = newOwnerScope;
    }
  }

  /// Enqueue a client interaction if enabled and not duplicated within the current session.
  /// Returns true if accepted into buffer.
  bool enqueue({
    required int productId,
    required DiscoveryClientEventType type,
    String? dedupSessionKey,
  }) {
    if (!enabled || _personalizationOptedOut || productId <= 0) {
      return false;
    }

    _evictExpired();

    final dedupKey = dedupSessionKey != null
        ? '${type.wireValue}:$productId:$dedupSessionKey'
        : null;
    if (dedupKey != null && _sessionDedupKeys.contains(dedupKey)) {
      return false;
    }

    if (bufferedEventCount >= maxBufferedEvents) {
      return false; // Drop best-effort telemetry when buffer is full
    }

    if (dedupKey != null) {
      _sessionDedupKeys.add(dedupKey);
    }

    _buffer.add(
      DiscoveryEventItem(
        eventId: _uuid.v4(),
        productId: productId,
        type: type,
        occurredAtUtc: _clock(),
        privacyEpoch: _privacyEpoch,
      ),
    );

    return true;
  }

  /// Returns the current immutable in-flight batch (for retries), or seals a new batch.
  DiscoveryEventBatch? takeNextBatchForSend() {
    if (!enabled) {
      return null;
    }

    _evictExpired();

    if (_inFlightBatch != null) {
      return _inFlightBatch;
    }

    if (_buffer.isEmpty) {
      return null;
    }

    final takeCount = min(maxBatchSize, _buffer.length);
    final chunk = List<DiscoveryEventItem>.unmodifiable(
      _buffer.sublist(0, takeCount),
    );
    _buffer.removeRange(0, takeCount);

    _inFlightBatch = DiscoveryEventBatch(
      batchId: _uuid.v4(),
      schemaVersion: 1,
      events: chunk,
      createdAtUtc: _clock(),
    );

    return _inFlightBatch;
  }

  /// Mark the current in-flight batch as durably accepted (HTTP 200/202).
  void markBatchAccepted(String batchId) {
    if (_inFlightBatch?.batchId == batchId) {
      _inFlightBatch = null;
    }
  }

  /// Record a retryable failure for the in-flight batch and compute jittered backoff.
  Duration recordBatchFailure(String batchId) {
    if (_inFlightBatch?.batchId == batchId) {
      final nextAttempts = _inFlightBatch!.attempts + 1;
      _inFlightBatch = _inFlightBatch!.copyWith(attempts: nextAttempts);
      final expMs = baseBackoff.inMilliseconds * pow(2, min(nextAttempts - 1, 8));
      final cappedMs = min(expMs.toInt(), maxBackoff.inMilliseconds);
      final jitterMs = _random.nextInt(max(1, (cappedMs * 0.2).toInt()));
      return Duration(milliseconds: cappedMs + jitterMs);
    }

    return baseBackoff;
  }

  void _evictExpired() {
    final cutoff = _clock().subtract(maxEventAge);
    _buffer.removeWhere((item) => item.occurredAtUtc.isBefore(cutoff));
    if (_inFlightBatch != null && _inFlightBatch!.createdAtUtc.isBefore(cutoff)) {
      _inFlightBatch = null;
    }
  }
}

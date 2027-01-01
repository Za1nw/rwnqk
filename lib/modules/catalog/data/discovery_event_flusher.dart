import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:rwnaqk_frontend/core/network/api_exceptions.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/catalog_endpoints.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/discovery_event_batch_queue.dart';

/// Periodic, threshold-aware, non-blocking flusher for [DiscoveryEventBatchQueue].
///
/// Guarantees:
/// - Server feature flags are authoritative: HTTP 503 (`disabled`) pauses flushing
///   so Remote Config can never override server-side disablement.
/// - Respects foreground/background lifecycle via [setAppInForeground].
/// - Never drops an accepted/in-flight batch on transient network failure; keeps
///   the exact immutable batchId with jittered exponential backoff.
/// - Emits privacy-safe debug logs ONLY in `kDebugMode` (zero tokens/PII).
class DiscoveryEventFlusher {
  DiscoveryEventFlusher({
    required this.queue,
    required this.sendBatch,
    this.flushInterval = const Duration(seconds: 45),
    this.strongSignalDebounce = const Duration(seconds: 4),
    this.flushThreshold = 25,
    this.onServerDisabled,
  });

  final DiscoveryEventBatchQueue queue;
  final Future<Response<dynamic>> Function(
    String path,
    Map<String, dynamic> body,
  ) sendBatch;
  final Duration flushInterval;
  final Duration strongSignalDebounce;
  final int flushThreshold;
  final void Function()? onServerDisabled;

  Timer? _timer;
  Timer? _strongDebounceTimer;
  bool _isFlushing = false;
  bool _isInForeground = true;
  bool _serverDisabled = false;
  bool _authPaused = false;
  DateTime? _nextAllowedFlushAt;

  bool get isServerDisabled => _serverDisabled;
  bool get isRunning => _timer != null;
  bool get hasPendingDebounce => _strongDebounceTimer != null;

  void _log(String message) {
    if (kDebugMode) {
      debugPrint('[DiscoveryFlusher] $message');
    }
  }

  void start() {
    if (!queue.enabled || _timer != null || _serverDisabled || _authPaused) {
      _log(
        'start skipped (enabled=${queue.enabled}, running=${_timer != null}, serverDisabled=$_serverDisabled, authPaused=$_authPaused)',
      );
      return;
    }

    _timer = Timer.periodic(flushInterval, (_) {
      if (_isInForeground && !_serverDisabled && !_authPaused) {
        unawaited(flushNow());
      }
    });
    _log(
      'started (interval=${flushInterval.inSeconds}s, threshold=$flushThreshold, buffered=${queue.bufferedEventCount})',
    );
  }

  void _cancelTimers() {
    _timer?.cancel();
    _timer = null;
    _strongDebounceTimer?.cancel();
    _strongDebounceTimer = null;
  }

  void setAppInForeground(bool inForeground) {
    _isInForeground = inForeground;
    if (!inForeground) {
      _cancelTimers();
      _log('paused (app backgrounded)');
    } else if (queue.enabled && !_serverDisabled && !_authPaused) {
      start();
    }
  }

  /// Notify the flusher that an event was appended to [queue].
  ///
  /// When [isStrongSignal] is true (`engaged_view`, `added_to_cart`, `removed_from_cart`),
  /// schedules a coalesced, non-blocking debounced early flush so recent shopping intent
  /// reaches the server quickly without issuing one HTTP request per interaction.
  void onEventEnqueued({bool isStrongSignal = false}) {
    if (!queue.enabled || !_isInForeground || _serverDisabled || _authPaused) {
      _log(
        'event enqueue ignored by flusher (enabled=${queue.enabled}, fg=$_isInForeground, serverDisabled=$_serverDisabled, authPaused=$_authPaused)',
      );
      return;
    }
    if (_timer == null) {
      start();
    }
    if (queue.bufferedEventCount >= flushThreshold) {
      _strongDebounceTimer?.cancel();
      _strongDebounceTimer = null;
      unawaited(flushNow());
      return;
    }
    if (isStrongSignal) {
      _strongDebounceTimer?.cancel();
      _strongDebounceTimer = Timer(strongSignalDebounce, () {
        _strongDebounceTimer = null;
        if (_isInForeground && !_serverDisabled && !_authPaused) {
          unawaited(flushNow());
        }
      });
    }
  }

  Future<bool> flushNow() async {
    if (!queue.enabled || _isFlushing || _serverDisabled || _authPaused) {
      return false;
    }

    final now = DateTime.now().toUtc();
    if (_nextAllowedFlushAt != null && now.isBefore(_nextAllowedFlushAt!)) {
      return false;
    }

    final batch = queue.takeNextBatchForSend();
    if (batch == null) {
      return false;
    }

    _isFlushing = true;
    _log(
      'sending batch=${batch.batchId} events=${batch.events.length} attempt=${batch.attempts + 1} path=${CatalogEndpoints.productEvents}',
    );
    try {
      final response = await sendBatch(
        CatalogEndpoints.productEvents,
        batch.toJson(),
      );
      final code = response.statusCode ?? 0;
      final statusLabel =
          response.data is Map ? (response.data as Map)['status']?.toString() : null;
      _log('response http=$code status=$statusLabel batch=${batch.batchId}');

      if (code == 200 || code == 202) {
        queue.markBatchAccepted(batch.batchId);
        _nextAllowedFlushAt = null;
        return true;
      }

      return _handleHttpFailure(code, statusLabel, batch.batchId);
    } on ApiException catch (e) {
      final code = e.statusCode ?? 0;
      final statusLabel = e.rawResponse is Map
          ? (e.rawResponse as Map)['status']?.toString()
          : null;
      _log('api error http=$code type=${e.runtimeType} status=$statusLabel');
      return _handleHttpFailure(code, statusLabel, batch.batchId);
    } on DioException catch (e) {
      final code = e.response?.statusCode ?? 0;
      final statusLabel = e.response?.data is Map
          ? (e.response!.data as Map)['status']?.toString()
          : null;
      _log('dio error http=$code type=${e.type.name} status=$statusLabel');
      return _handleHttpFailure(code, statusLabel, batch.batchId);
    } catch (e) {
      _log('unexpected error: ${e.runtimeType}');
      final delay = queue.recordBatchFailure(batch.batchId);
      _nextAllowedFlushAt = DateTime.now().toUtc().add(delay);
      return false;
    } finally {
      _isFlushing = false;
    }
  }

  bool _handleHttpFailure(int code, String? statusLabel, String batchId) {
    if (code == 503 && statusLabel == 'disabled') {
      // Server flag or canary gate is authoritative; pause flushing.
      _serverDisabled = true;
      _cancelTimers();
      onServerDisabled?.call();
      _log('paused: server disabled (503)');
      return false;
    }

    if (code == 401 || code == 403) {
      _authPaused = true;
      _cancelTimers();
      _log('paused: auth rejected (http=$code)');
      return false;
    }

    if (code == 422) {
      // Non-retryable malformed batch; drop it so future valid batches aren't blocked.
      queue.markBatchAccepted(batchId);
      _nextAllowedFlushAt = null;
      _log('dropped invalid batch (http=422) batch=$batchId');
      return false;
    }

    final delay = queue.recordBatchFailure(batchId);
    _nextAllowedFlushAt = DateTime.now().toUtc().add(delay);
    _log('retry scheduled in ${delay.inSeconds}s (http=$code)');
    return false;
  }

  void dispose() {
    _cancelTimers();
  }
}

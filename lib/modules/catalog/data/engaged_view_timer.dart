import 'dart:async';

/// Lifecycle- and visibility-aware accumulator for `product_engaged_view`.
///
/// Guarantees:
/// - Accumulates time **only** while [isActive] is `true` (app is resumed,
///   details route is current, and TickerMode is enabled).
/// - Pauses immediately when backgrounded or obscured by another route/dialog.
/// - Resumes from accumulated progress without double-counting.
/// - Fires [onEngaged] **at most once** after [threshold] of real active time.
class EngagedViewTimer {
  EngagedViewTimer({
    required this.onEngaged,
    this.threshold = const Duration(seconds: 8),
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final void Function() onEngaged;
  final Duration threshold;
  final DateTime Function() _clock;

  Timer? _timer;
  DateTime? _segmentStartedAt;
  Duration _accumulated = Duration.zero;
  bool _fired = false;
  bool _disposed = false;
  bool _active = false;

  bool get hasFired => _fired;
  bool get isActive => _active;
  Duration get accumulated => _accumulated;

  void setActive(bool active) {
    if (_disposed || _fired || _active == active) {
      return;
    }

    _active = active;
    if (active) {
      _startSegment();
    } else {
      _pauseSegment();
    }
  }

  void _startSegment() {
    final remaining = threshold - _accumulated;
    if (remaining <= Duration.zero) {
      _fire();
      return;
    }

    _segmentStartedAt = _clock();
    _timer?.cancel();
    _timer = Timer(remaining, () {
      if (_disposed || _fired || !_active) return;
      final started = _segmentStartedAt;
      if (started != null) {
        _accumulated += _clock().difference(started);
        _segmentStartedAt = null;
      }
      if (_accumulated >= threshold) {
        _fire();
      } else {
        _startSegment();
      }
    });
  }

  void _pauseSegment() {
    _timer?.cancel();
    _timer = null;
    final started = _segmentStartedAt;
    if (started != null) {
      final elapsed = _clock().difference(started);
      if (!elapsed.isNegative) {
        _accumulated += elapsed;
      }
      _segmentStartedAt = null;
    }
  }

  void _fire() {
    if (_fired || _disposed) return;
    _fired = true;
    _active = false;
    _timer?.cancel();
    _timer = null;
    _segmentStartedAt = null;
    onEngaged();
  }

  void dispose() {
    _disposed = true;
    _active = false;
    _timer?.cancel();
    _timer = null;
    _segmentStartedAt = null;
  }
}

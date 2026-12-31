import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Pure-Flutter, zero-dependency viewport visibility tracker for product cards.
///
/// Avoids adding `visibility_detector` by inspecting the card's actual
/// [RenderBox] bounds against the enclosing [Scrollable] viewport (and route /
/// ticker / app lifecycle state).
///
/// Fires [onVisible] **at most once** per [trackingKey] when at least
/// [minVisibleFraction] (default 50%) of the card height remains continuously
/// inside the viewport for [minDwellDuration] (default 1 second).
/// Fast scroll-bys and offscreen widgets built inside `cacheExtent` do NOT fire.
class ListingImpressionTracker extends StatefulWidget {
  const ListingImpressionTracker({
    super.key,
    required this.trackingKey,
    required this.onVisible,
    required this.child,
    this.minVisibleFraction = 0.5,
    this.minDwellDuration = const Duration(seconds: 1),
  });

  final String trackingKey;
  final VoidCallback onVisible;
  final Widget child;
  final double minVisibleFraction;
  final Duration minDwellDuration;

  @override
  State<ListingImpressionTracker> createState() =>
      _ListingImpressionTrackerState();
}

class _ListingImpressionTrackerState extends State<ListingImpressionTracker>
    with WidgetsBindingObserver {
  String? _reportedKey;
  ScrollPosition? _scrollPosition;
  bool _checkScheduled = false;
  Timer? _dwellTimer;
  String? _pendingKey;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scheduleCheck();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final nextPosition = Scrollable.maybeOf(context)?.position;
    if (_scrollPosition != nextPosition) {
      _scrollPosition?.removeListener(_scheduleCheck);
      _scrollPosition = nextPosition;
      _scrollPosition?.addListener(_scheduleCheck);
    }
    _scheduleCheck();
  }

  @override
  void didUpdateWidget(covariant ListingImpressionTracker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.trackingKey != widget.trackingKey) {
      _cancelDwell();
      _scheduleCheck();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _scheduleCheck();
    } else {
      _cancelDwell();
    }
  }

  @override
  void dispose() {
    _cancelDwell();
    _scrollPosition?.removeListener(_scheduleCheck);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _cancelDwell() {
    _dwellTimer?.cancel();
    _dwellTimer = null;
    _pendingKey = null;
  }

  void _scheduleCheck() {
    if (_checkScheduled || _reportedKey == widget.trackingKey) return;
    _checkScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkScheduled = false;
      if (!mounted) return;
      _checkVisibility();
    });
  }

  bool _isCurrentlyQualified() {
    // 1) App must be in foreground (or null before first lifecycle event in tests).
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (lifecycle != null && lifecycle != AppLifecycleState.resumed) {
      return false;
    }

    // 2) Route must be on top and ticker active (not hidden in IndexedStack tab).
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) {
      return false;
    }
    if (!TickerMode.valuesOf(context).enabled) {
      return false;
    }

    // 3) Compute actual visible intersection inside viewport rect.
    final renderObject = context.findRenderObject();
    if (renderObject is! RenderBox ||
        !renderObject.attached ||
        !renderObject.hasSize) {
      return false;
    }
    final size = renderObject.size;
    if (size.height <= 0 || size.width <= 0) return false;

    final topLeft = renderObject.localToGlobal(Offset.zero);
    final bottomRight = renderObject.localToGlobal(
      Offset(size.width, size.height),
    );
    final itemRect = Rect.fromPoints(topLeft, bottomRight);

    final scrollableBox =
        Scrollable.maybeOf(context)?.context.findRenderObject();
    final Rect viewportRect;
    if (scrollableBox is RenderBox &&
        scrollableBox.attached &&
        scrollableBox.hasSize) {
      final vpTopLeft = scrollableBox.localToGlobal(Offset.zero);
      viewportRect = vpTopLeft & scrollableBox.size;
    } else {
      viewportRect = Offset.zero & MediaQuery.sizeOf(context);
    }

    final visibleTop = math.max(itemRect.top, viewportRect.top);
    final visibleBottom = math.min(itemRect.bottom, viewportRect.bottom);
    final visibleHeight = math.max(0.0, visibleBottom - visibleTop);
    final fraction = visibleHeight / size.height;

    final horizontallyVisible =
        itemRect.right > viewportRect.left && itemRect.left < viewportRect.right;

    return horizontallyVisible && fraction >= widget.minVisibleFraction;
  }

  void _checkVisibility() {
    if (_reportedKey == widget.trackingKey) return;

    if (!_isCurrentlyQualified()) {
      _cancelDwell();
      return;
    }

    if (widget.minDwellDuration <= Duration.zero) {
      _reportedKey = widget.trackingKey;
      widget.onVisible();
      return;
    }

    // Already counting continuous dwell for this exact key.
    if (_dwellTimer != null && _pendingKey == widget.trackingKey) {
      return;
    }

    _cancelDwell();
    final key = widget.trackingKey;
    _pendingKey = key;
    _dwellTimer = Timer(widget.minDwellDuration, () {
      _dwellTimer = null;
      _pendingKey = null;
      if (!mounted || _reportedKey == key || widget.trackingKey != key) return;
      if (_isCurrentlyQualified()) {
        _reportedKey = key;
        widget.onVisible();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return widget.child;
  }
}

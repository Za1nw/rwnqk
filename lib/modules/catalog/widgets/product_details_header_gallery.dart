import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/widgets/app_network_image.dart';

class ProductDetailsHeaderGallery extends StatefulWidget {
  final List<String> images;
  final int? selectedIndex;
  final double radius;
  final bool isFavorite;
  final VoidCallback? onFavorite;
  final String? discountText;

  const ProductDetailsHeaderGallery({
    super.key,
    required this.images,
    this.selectedIndex,
    required this.radius,
    required this.isFavorite,
    required this.onFavorite,
    this.discountText,
  });

  @override
  State<ProductDetailsHeaderGallery> createState() =>
      _ProductDetailsHeaderGalleryState();
}

class _ProductDetailsHeaderGalleryState
    extends State<ProductDetailsHeaderGallery> {
  static const double _thumbnailSize = 56;
  static const double _thumbnailSpacing = 8;

  late final PageController _pageController;
  late final ScrollController _thumbScrollController;
  final Map<int, GlobalKey<_ZoomableGalleryImageState>> _pageZoomKeys = {};

  int _index = 0;
  bool _isCurrentZoomed = false;

  @override
  void initState() {
    super.initState();
    final initial =
        widget.images.isNotEmpty && widget.selectedIndex != null
            ? widget.selectedIndex!.clamp(0, widget.images.length - 1)
            : 0;
    _index = initial;
    _pageController = PageController(initialPage: initial);
    _thumbScrollController = ScrollController();
    if (initial > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollThumbnailIntoView(initial);
      });
    }
  }

  @override
  void didUpdateWidget(covariant ProductDetailsHeaderGallery oldWidget) {
    super.didUpdateWidget(oldWidget);
    final imagesChanged = !_sameImageList(oldWidget.images, widget.images);
    final targetIndex =
        widget.images.isNotEmpty && widget.selectedIndex != null
            ? widget.selectedIndex!.clamp(0, widget.images.length - 1)
            : null;

    if (imagesChanged) {
      _pageZoomKeys.clear();
      _isCurrentZoomed = false;
      _index = targetIndex ?? 0;
      if (_pageController.hasClients) {
        _pageController.jumpToPage(_index);
      }
      _scrollThumbnailIntoView(_index);
    } else if (targetIndex != null &&
        targetIndex != oldWidget.selectedIndex &&
        targetIndex != _index) {
      _pageZoomKeys[_index]?.currentState?.resetZoom(animate: false);
      _isCurrentZoomed = false;
      _index = targetIndex;
      if (_pageController.hasClients) {
        _pageController.animateToPage(
          targetIndex,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeInOutCubic,
        );
      }
      _scrollThumbnailIntoView(targetIndex);
    } else if (widget.images.isNotEmpty && _index >= widget.images.length) {
      _index = widget.images.length - 1;
      _isCurrentZoomed = false;
    }
  }

  bool _sameImageList(List<String> a, List<String> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  void dispose() {
    _pageController.dispose();
    _thumbScrollController.dispose();
    super.dispose();
  }

  String _heroTagFor(int index, String url) =>
      'product_gallery_${identityHashCode(this)}_${index}_${url.hashCode}';

  Color _imageSurfaceColor(BuildContext context) {
    return context.isDark
        ? context.muted.withValues(alpha: 0.35)
        : const Color(0xFFF6F7F9);
  }

  void _openFullScreenViewer(int initialIndex) {
    if (widget.images.isEmpty) return;
    HapticFeedback.lightImpact();
    _pageZoomKeys[_index]?.currentState?.resetZoom(animate: false);
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        opaque: false,
        barrierColor: Colors.black.withValues(alpha: 0.94),
        transitionDuration: const Duration(milliseconds: 240),
        reverseTransitionDuration: const Duration(milliseconds: 200),
        pageBuilder: (ctx, anim, _) => _FullScreenImageViewer(
          images: widget.images,
          initialIndex: initialIndex,
          heroTagBuilder: _heroTagFor,
          onIndexChanged: (newIdx) {
            if (!mounted) return;
            if (newIdx != _index &&
                newIdx >= 0 &&
                newIdx < widget.images.length) {
              setState(() {
                _index = newIdx;
                _isCurrentZoomed = false;
              });
              if (_pageController.hasClients) {
                _pageController.jumpToPage(newIdx);
              }
              _scrollThumbnailIntoView(newIdx);
            }
          },
        ),
        transitionsBuilder: (ctx, anim, _, child) =>
            FadeTransition(opacity: anim, child: child),
      ),
    );
  }

  void _goToIndex(int index) {
    if (index == _index) return;
    HapticFeedback.selectionClick();
    _pageZoomKeys[_index]?.currentState?.resetZoom(animate: false);
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeInOutCubic,
    );
  }

  void _scrollThumbnailIntoView(int index) {
    if (!_thumbScrollController.hasClients) return;
    final viewport = _thumbScrollController.position.viewportDimension;
    final itemExtent = _thumbnailSize + _thumbnailSpacing;
    final target =
        (index * itemExtent) - (viewport / 2) + (_thumbnailSize / 2);
    final clamped = target.clamp(
      0.0,
      _thumbScrollController.position.maxScrollExtent,
    );
    _thumbScrollController.animateTo(
      clamped,
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
    );
  }

  GlobalKey<_ZoomableGalleryImageState> _zoomKeyFor(int index) {
    return _pageZoomKeys.putIfAbsent(
      index,
      () => GlobalKey<_ZoomableGalleryImageState>(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final images = widget.images;
    final safeCount = math.max(1, images.length);
    final surfaceColor = _imageSurfaceColor(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(widget.radius),
          child: Container(
            color: surfaceColor,
            child: AspectRatio(
              aspectRatio: 1.0,
              child: Stack(
                children: [
                  PageView.builder(
                    controller: _pageController,
                    physics: _isCurrentZoomed
                        ? const NeverScrollableScrollPhysics()
                        : const BouncingScrollPhysics(),
                    itemCount: safeCount,
                    onPageChanged: (value) {
                      _pageZoomKeys[_index]?.currentState?.resetZoom(
                        animate: false,
                      );
                      setState(() {
                        _index = value;
                        _isCurrentZoomed = false;
                      });
                      _scrollThumbnailIntoView(value);
                    },
                    itemBuilder: (_, idx) {
                      if (images.isEmpty) {
                        return Container(
                          color: surfaceColor,
                          alignment: Alignment.center,
                          child: Icon(
                            Icons.image_outlined,
                            size: 48,
                            color: context.mutedForeground.withValues(
                              alpha: 0.7,
                            ),
                          ),
                        );
                      }

                      final url = images[idx];
                      return _ZoomableGalleryImage(
                        key: _zoomKeyFor(idx),
                        imageUrl: url,
                        heroTag: _heroTagFor(idx, url),
                        onTap: () => _openFullScreenViewer(idx),
                        onZoomChanged: (zoomed) {
                          if (idx != _index || _isCurrentZoomed == zoomed) {
                            return;
                          }
                          setState(() => _isCurrentZoomed = zoomed);
                        },
                      );
                    },
                  ),

                  // Favorite Button
                  if (widget.onFavorite != null)
                    PositionedDirectional(
                      top: 12,
                      end: 12,
                      child: _TopCircleAction(
                        onTap: widget.onFavorite!,
                        icon: widget.isFavorite
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        iconColor: widget.isFavorite
                            ? const Color(0xFFEF4444)
                            : context.foreground,
                      ),
                    ),

                  // Discount Pill & Image Counter
                  PositionedDirectional(
                    top: 12,
                    start: 12,
                    child: IgnorePointer(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (widget.discountText != null &&
                              widget.discountText!.trim().isNotEmpty) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: BrandColors.burgundy,
                                borderRadius: BorderRadius.circular(999),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.14),
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: Text(
                                widget.discountText!,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 11.5,
                                  height: 1.0,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                          ],
                          if (images.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.50),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.18),
                                  width: 0.8,
                                ),
                              ),
                              child: Text(
                                '${(_index + 1).clamp(1, safeCount)}/$safeCount',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 11,
                                  height: 1.0,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),

                  // Reset Zoom Pill (when zoomed inline)
                  if (_isCurrentZoomed)
                    PositionedDirectional(
                      bottom: 12,
                      start: 12,
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            _pageZoomKeys[_index]?.currentState?.resetZoom();
                          },
                          borderRadius: BorderRadius.circular(999),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.62),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.22),
                                width: 0.8,
                              ),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.zoom_out_map_rounded,
                                  color: Colors.white,
                                  size: 14,
                                ),
                                SizedBox(width: 4),
                                Text(
                                  'إعادة الضبط',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    height: 1.0,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),

                  // Fullscreen Zoom Button
                  if (images.isNotEmpty)
                    PositionedDirectional(
                      bottom: 12,
                      end: 12,
                      child: Tooltip(
                        message: 'تكبير الصورة',
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () => _openFullScreenViewer(_index),
                            borderRadius: BorderRadius.circular(999),
                            child: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.50),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.20),
                                  width: 0.8,
                                ),
                              ),
                              child: const Icon(
                                Icons.open_in_full_rounded,
                                color: Colors.white,
                                size: 16,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),

                  // Page indicator dots
                  if (safeCount > 1 && !_isCurrentZoomed)
                    Positioned(
                      bottom: 14,
                      left: 0,
                      right: 0,
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.30),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: List.generate(math.min(6, safeCount), (
                              d,
                            ) {
                              final maxDots = math.min(6, safeCount);
                              final currentDotIndex = _index.clamp(
                                0,
                                maxDots - 1,
                              );
                              final active = d == currentDotIndex;

                              return AnimatedContainer(
                                duration: const Duration(milliseconds: 220),
                                curve: Curves.easeOutCubic,
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 2.5,
                                ),
                                width: active ? 18 : 6,
                                height: 5.5,
                                decoration: BoxDecoration(
                                  color: active
                                      ? Colors.white
                                      : Colors.white.withValues(alpha: 0.50),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              );
                            }),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),

        // Thumbnail strip
        if (images.length > 1) ...[
          const SizedBox(height: 10),
          SizedBox(
            height: _thumbnailSize,
            child: ListView.separated(
              controller: _thumbScrollController,
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 2),
              itemCount: images.length,
              separatorBuilder: (_, _) =>
                  const SizedBox(width: _thumbnailSpacing),
              itemBuilder: (ctx, idx) {
                final isSelected = idx == _index;

                return InkWell(
                  onTap: () => _goToIndex(idx),
                  borderRadius: BorderRadius.circular(11),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    width: _thumbnailSize,
                    height: _thumbnailSize,
                    padding: const EdgeInsets.all(2.5),
                    decoration: BoxDecoration(
                      color: surfaceColor,
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(
                        color: isSelected
                            ? context.primary
                            : context.border.withValues(alpha: 0.55),
                        width: isSelected ? 2 : 1,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        color: context.isDark ? context.card : Colors.white,
                        padding: const EdgeInsets.all(2),
                        child: AppNetworkImage(
                          url: images[idx],
                          fit: BoxFit.contain,
                          backgroundColor: context.isDark
                              ? context.card
                              : Colors.white,
                          memCacheWidth: 200,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
  }
}

class _ZoomableGalleryImage extends StatefulWidget {
  final String imageUrl;
  final String heroTag;
  final VoidCallback onTap;
  final ValueChanged<bool> onZoomChanged;

  const _ZoomableGalleryImage({
    super.key,
    required this.imageUrl,
    required this.heroTag,
    required this.onTap,
    required this.onZoomChanged,
  });

  @override
  State<_ZoomableGalleryImage> createState() => _ZoomableGalleryImageState();
}

class _ZoomableGalleryImageState extends State<_ZoomableGalleryImage>
    with SingleTickerProviderStateMixin {
  static const double _doubleTapScale = 2.4;
  static const double _zoomThreshold = 1.02;

  late final TransformationController _transformationController;
  late final AnimationController _animationController;
  Animation<Matrix4>? _zoomAnimation;
  TapDownDetails? _doubleTapDetails;
  bool _isZoomed = false;

  @override
  void initState() {
    super.initState();
    _transformationController = TransformationController()
      ..addListener(_handleTransformChanged);
    _animationController =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 240),
        )..addListener(() {
          final anim = _zoomAnimation;
          if (anim != null) {
            _transformationController.value = anim.value;
          }
        });
  }

  @override
  void dispose() {
    _animationController.dispose();
    _transformationController
      ..removeListener(_handleTransformChanged)
      ..dispose();
    super.dispose();
  }

  void _handleTransformChanged() {
    final scale = _transformationController.value.getMaxScaleOnAxis();
    final zoomed = scale > _zoomThreshold;
    if (zoomed != _isZoomed) {
      _isZoomed = zoomed;
      widget.onZoomChanged(zoomed);
    }
  }

  void resetZoom({bool animate = true}) {
    if (!_isZoomed && _transformationController.value.isIdentity()) {
      return;
    }
    if (!animate) {
      _animationController.stop();
      _transformationController.value = Matrix4.identity();
      return;
    }
    _animateToMatrix(Matrix4.identity());
  }

  void _animateToMatrix(Matrix4 target) {
    _zoomAnimation = Matrix4Tween(
      begin: _transformationController.value,
      end: target,
    ).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOutCubic),
    );
    _animationController.forward(from: 0);
  }

  void _handleDoubleTap() {
    if (_isZoomed) {
      HapticFeedback.selectionClick();
      _animateToMatrix(Matrix4.identity());
      return;
    }

    final tapPosition = _doubleTapDetails?.localPosition;
    if (tapPosition == null) {
      return;
    }
    HapticFeedback.selectionClick();
    final target = Matrix4.identity()
      ..translateByDouble(
        -tapPosition.dx * (_doubleTapScale - 1),
        -tapPosition.dy * (_doubleTapScale - 1),
        0,
        1,
      )
      ..scaleByDouble(_doubleTapScale, _doubleTapScale, 1, 1);
    _animateToMatrix(target);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _isZoomed ? null : widget.onTap,
      onDoubleTapDown: (details) => _doubleTapDetails = details,
      onDoubleTap: _handleDoubleTap,
      child: InteractiveViewer(
        transformationController: _transformationController,
        minScale: 1.0,
        maxScale: 3.5,
        panEnabled: _isZoomed,
        scaleEnabled: true,
        clipBehavior: Clip.hardEdge,
        onInteractionEnd: (_) {
          final scale = _transformationController.value.getMaxScaleOnAxis();
          if (scale <= _zoomThreshold) {
            _animateToMatrix(Matrix4.identity());
          }
        },
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Center(
            child: Hero(
              tag: widget.heroTag,
              child: AppNetworkImage(
                url: widget.imageUrl,
                fit: BoxFit.contain,
                filterQuality: FilterQuality.medium,
                backgroundColor: Colors.transparent,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TopCircleAction extends StatelessWidget {
  final VoidCallback onTap;
  final IconData icon;
  final Color iconColor;

  const _TopCircleAction({
    required this.onTap,
    required this.icon,
    required this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Ink(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: context.background.withValues(alpha: 0.92),
            shape: BoxShape.circle,
            border: Border.all(color: context.border.withValues(alpha: 0.25)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.12),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Icon(icon, size: 20, color: iconColor),
        ),
      ),
    );
  }
}

class _FullScreenImageViewer extends StatefulWidget {
  final List<String> images;
  final int initialIndex;
  final String Function(int index, String url) heroTagBuilder;
  final ValueChanged<int>? onIndexChanged;

  const _FullScreenImageViewer({
    required this.images,
    required this.initialIndex,
    required this.heroTagBuilder,
    this.onIndexChanged,
  });

  @override
  State<_FullScreenImageViewer> createState() => _FullScreenImageViewerState();
}

class _FullScreenImageViewerState extends State<_FullScreenImageViewer> {
  static const double _thumbSize = 52;
  static const double _thumbGap = 8;

  late final PageController _pageController;
  late final ScrollController _thumbScrollController;
  final Map<int, GlobalKey<_FullScreenZoomablePageState>> _zoomKeys = {};

  late int _currentIndex;
  bool _isCurrentZoomed = false;
  double _dragOffsetY = 0;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex.clamp(0, widget.images.length - 1);
    _pageController = PageController(initialPage: _currentIndex);
    _thumbScrollController = ScrollController();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollThumbIntoView(_currentIndex);
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    _thumbScrollController.dispose();
    super.dispose();
  }

  GlobalKey<_FullScreenZoomablePageState> _zoomKeyFor(int index) {
    return _zoomKeys.putIfAbsent(
      index,
      () => GlobalKey<_FullScreenZoomablePageState>(),
    );
  }

  void _scrollThumbIntoView(int index) {
    if (!_thumbScrollController.hasClients) return;
    final viewport = _thumbScrollController.position.viewportDimension;
    final extent = _thumbSize + _thumbGap;
    final target = (index * extent) - (viewport / 2) + (_thumbSize / 2);
    final clamped = target.clamp(
      0.0,
      _thumbScrollController.position.maxScrollExtent,
    );
    _thumbScrollController.animateTo(
      clamped,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
    );
  }

  void _goToPage(int index) {
    if (index == _currentIndex) return;
    HapticFeedback.selectionClick();
    _zoomKeys[_currentIndex]?.currentState?.resetZoom(animate: false);
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeInOutCubic,
    );
  }

  void _toggleZoomButton() {
    HapticFeedback.selectionClick();
    _zoomKeys[_currentIndex]?.currentState?.toggleZoom();
  }

  void _handleVerticalDragUpdate(DragUpdateDetails details) {
    if (_isCurrentZoomed) return;
    setState(() {
      _dragOffsetY += details.delta.dy;
    });
  }

  void _handleVerticalDragEnd(DragEndDetails details) {
    if (_isCurrentZoomed) return;
    final velocity = details.primaryVelocity ?? 0;
    if (_dragOffsetY.abs() > 110 || velocity.abs() > 650) {
      Navigator.of(context).pop();
    } else {
      setState(() => _dragOffsetY = 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.images.length;
    final dragProgress = (_dragOffsetY.abs() / 280).clamp(0.0, 1.0);
    final bgOpacity = (1.0 - dragProgress * 0.65).clamp(0.35, 1.0);

    return Scaffold(
      backgroundColor: Colors.black.withValues(alpha: bgOpacity),
      body: SafeArea(
        child: Stack(
          children: [
            GestureDetector(
              onVerticalDragUpdate:
                  _isCurrentZoomed ? null : _handleVerticalDragUpdate,
              onVerticalDragEnd:
                  _isCurrentZoomed ? null : _handleVerticalDragEnd,
              child: Transform.translate(
                offset: Offset(0, _dragOffsetY),
                child: PageView.builder(
                  controller: _pageController,
                  physics: _isCurrentZoomed
                      ? const NeverScrollableScrollPhysics()
                      : const BouncingScrollPhysics(),
                  itemCount: count,
                  onPageChanged: (v) {
                    _zoomKeys[_currentIndex]?.currentState?.resetZoom(
                      animate: false,
                    );
                    setState(() {
                      _currentIndex = v;
                      _isCurrentZoomed = false;
                    });
                    widget.onIndexChanged?.call(v);
                    _scrollThumbIntoView(v);
                  },
                  itemBuilder: (_, i) {
                    final url = widget.images[i];
                    return _FullScreenZoomablePage(
                      key: _zoomKeyFor(i),
                      imageUrl: url,
                      heroTag: widget.heroTagBuilder(i, url),
                      onZoomChanged: (zoomed) {
                        if (i != _currentIndex || _isCurrentZoomed == zoomed) {
                          return;
                        }
                        setState(() => _isCurrentZoomed = zoomed);
                      },
                    );
                  },
                ),
              ),
            ),

            // Top Controls Bar
            Positioned(
              top: 12,
              left: 14,
              right: 14,
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.16),
                      ),
                    ),
                    child: Text(
                      '${_currentIndex + 1} / $count',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                        height: 1.0,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Tooltip(
                    message: _isCurrentZoomed ? 'تصغير' : 'تكبير',
                    child: IconButton(
                      onPressed: _toggleZoomButton,
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.black.withValues(alpha: 0.45),
                        shape: CircleBorder(
                          side: BorderSide(
                            color: Colors.white.withValues(alpha: 0.16),
                          ),
                        ),
                      ),
                      icon: Icon(
                        _isCurrentZoomed
                            ? Icons.zoom_out_rounded
                            : Icons.zoom_in_rounded,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Tooltip(
                    message: 'إغلاق',
                    child: IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.black.withValues(alpha: 0.45),
                        shape: CircleBorder(
                          side: BorderSide(
                            color: Colors.white.withValues(alpha: 0.16),
                          ),
                        ),
                      ),
                      icon: const Icon(
                        Icons.close_rounded,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Bottom Thumbnail Strip (shown when multiple images & not dragging out)
            if (count > 1 && dragProgress < 0.25)
              Positioned(
                bottom: 18,
                left: 0,
                right: 0,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!_isCurrentZoomed)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Text(
                          'اضغط مرتين للتكبير • اسحب للأسفل للإغلاق',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.70),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    SizedBox(
                      height: _thumbSize,
                      child: ListView.separated(
                        controller: _thumbScrollController,
                        scrollDirection: Axis.horizontal,
                        physics: const BouncingScrollPhysics(),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: count,
                        separatorBuilder: (_, _) =>
                            const SizedBox(width: _thumbGap),
                        itemBuilder: (_, i) {
                          final active = i == _currentIndex;
                          return InkWell(
                            onTap: () => _goToPage(i),
                            borderRadius: BorderRadius.circular(10),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              width: _thumbSize,
                              height: _thumbSize,
                              padding: const EdgeInsets.all(2),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(
                                  alpha: active ? 0.18 : 0.08,
                                ),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: active
                                      ? Colors.white
                                      : Colors.white.withValues(alpha: 0.22),
                                  width: active ? 2 : 1,
                                ),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(7),
                                child: Opacity(
                                  opacity: active ? 1.0 : 0.6,
                                  child: AppNetworkImage(
                                    url: widget.images[i],
                                    fit: BoxFit.contain,
                                    backgroundColor: Colors.black,
                                    memCacheWidth: 200,
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _FullScreenZoomablePage extends StatefulWidget {
  final String imageUrl;
  final String heroTag;
  final ValueChanged<bool> onZoomChanged;

  const _FullScreenZoomablePage({
    super.key,
    required this.imageUrl,
    required this.heroTag,
    required this.onZoomChanged,
  });

  @override
  State<_FullScreenZoomablePage> createState() =>
      _FullScreenZoomablePageState();
}

class _FullScreenZoomablePageState extends State<_FullScreenZoomablePage>
    with SingleTickerProviderStateMixin {
  static const double _doubleTapScale = 2.8;
  static const double _zoomThreshold = 1.02;

  late final TransformationController _controller;
  late final AnimationController _animController;
  Animation<Matrix4>? _animation;
  TapDownDetails? _doubleTapDetails;
  bool _isZoomed = false;

  @override
  void initState() {
    super.initState();
    _controller = TransformationController()..addListener(_onTransformChanged);
    _animController =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 240),
        )..addListener(() {
          final anim = _animation;
          if (anim != null) {
            _controller.value = anim.value;
          }
        });
  }

  @override
  void dispose() {
    _animController.dispose();
    _controller
      ..removeListener(_onTransformChanged)
      ..dispose();
    super.dispose();
  }

  void _onTransformChanged() {
    final scale = _controller.value.getMaxScaleOnAxis();
    final zoomed = scale > _zoomThreshold;
    if (zoomed != _isZoomed) {
      _isZoomed = zoomed;
      widget.onZoomChanged(zoomed);
    }
  }

  void resetZoom({bool animate = true}) {
    if (!_isZoomed && _controller.value.isIdentity()) return;
    if (!animate) {
      _animController.stop();
      _controller.value = Matrix4.identity();
      return;
    }
    _animateTo(Matrix4.identity());
  }

  void toggleZoom() {
    if (_isZoomed) {
      _animateTo(Matrix4.identity());
      return;
    }
    final size = context.size;
    if (size == null) return;
    final center = Offset(size.width / 2, size.height / 2);
    final target = Matrix4.identity()
      ..translateByDouble(
        -center.dx * (_doubleTapScale - 1),
        -center.dy * (_doubleTapScale - 1),
        0,
        1,
      )
      ..scaleByDouble(_doubleTapScale, _doubleTapScale, 1, 1);
    _animateTo(target);
  }

  void _animateTo(Matrix4 target) {
    _animation = Matrix4Tween(begin: _controller.value, end: target).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOutCubic),
    );
    _animController.forward(from: 0);
  }

  void _handleDoubleTap() {
    HapticFeedback.selectionClick();
    if (_isZoomed) {
      _animateTo(Matrix4.identity());
      return;
    }
    final pos = _doubleTapDetails?.localPosition;
    if (pos == null) {
      toggleZoom();
      return;
    }
    final target = Matrix4.identity()
      ..translateByDouble(
        -pos.dx * (_doubleTapScale - 1),
        -pos.dy * (_doubleTapScale - 1),
        0,
        1,
      )
      ..scaleByDouble(_doubleTapScale, _doubleTapScale, 1, 1);
    _animateTo(target);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onDoubleTapDown: (d) => _doubleTapDetails = d,
      onDoubleTap: _handleDoubleTap,
      child: InteractiveViewer(
        transformationController: _controller,
        minScale: 1.0,
        maxScale: 4.5,
        panEnabled: true,
        scaleEnabled: true,
        boundaryMargin: EdgeInsets.zero,
        onInteractionEnd: (_) {
          if (_controller.value.getMaxScaleOnAxis() <= _zoomThreshold) {
            _animateTo(Matrix4.identity());
          }
        },
        child: SizedBox.expand(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 64),
            child: Center(
              child: Hero(
                tag: widget.heroTag,
                child: AppNetworkImage(
                  url: widget.imageUrl,
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.high,
                  memCacheWidth: 1440,
                  backgroundColor: Colors.transparent,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

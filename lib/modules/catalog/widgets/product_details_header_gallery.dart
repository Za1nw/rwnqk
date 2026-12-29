import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/services/cache/app_image_cache_manager.dart';
import 'package:rwnaqk_frontend/core/widgets/app_network_image.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/home_skeletons.dart';

class ProductDetailsHeaderGallery extends StatefulWidget {
  final List<String> images;
  final int? selectedIndex;
  final double radius;
  final BorderRadius? borderRadius;
  final bool isFavorite;
  final VoidCallback? onFavorite;
  final String? discountText;
  final double aspectRatio;
  final double heightScale;
  final double horizontalPaddingBelowGallery;
  final bool useWaveBottom;

  const ProductDetailsHeaderGallery({
    super.key,
    required this.images,
    this.selectedIndex,
    this.radius = 16.0,
    this.borderRadius,
    required this.isFavorite,
    required this.onFavorite,
    this.discountText,
    this.aspectRatio = 3 / 4,
    this.heightScale = 1.0,
    this.horizontalPaddingBelowGallery = 0,
    this.useWaveBottom = false,
  });

  @override
  State<ProductDetailsHeaderGallery> createState() =>
      _ProductDetailsHeaderGalleryState();
}

class _ProductDetailsHeaderGalleryState
    extends State<ProductDetailsHeaderGallery> {
  static const double _thumbnailSize = 48;
  static const double _thumbnailSpacing = 8;
  static const int _maxVisibleThumbnails = 4;
  static const double _minAspectRatio = 0.62;
  static const double _maxAspectRatio = 1.0;

  late final PageController _pageController;
  late final ScrollController _thumbScrollController;
  final Set<String> _preloadedUrls = <String>{};
  final Map<String, double> _resolvedAspectRatios = <String, double>{};
  final Set<String> _resolvingUrls = <String>{};
  final List<(ImageStream, ImageStreamListener)> _activeStreamListeners = [];

  int _index = 0;
  late double _currentAspectRatio;

  @override
  void initState() {
    super.initState();
    final initial = widget.images.isNotEmpty && widget.selectedIndex != null
        ? widget.selectedIndex!.clamp(0, widget.images.length - 1)
        : 0;
    _index = initial;
    _currentAspectRatio = widget.aspectRatio;
    _pageController = PageController(initialPage: initial);
    _thumbScrollController = ScrollController();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _syncAspectRatioForCurrentImage();
      _preloadAdjacentImages(_index);
      if (initial > 0) {
        _scrollThumbnailIntoView(initial);
      }
    });
  }

  @override
  void didUpdateWidget(covariant ProductDetailsHeaderGallery oldWidget) {
    super.didUpdateWidget(oldWidget);
    final imagesChanged = !_sameImageList(oldWidget.images, widget.images);
    final targetIndex = widget.images.isNotEmpty && widget.selectedIndex != null
        ? widget.selectedIndex!.clamp(0, widget.images.length - 1)
        : null;

    if (imagesChanged) {
      _preloadedUrls.clear();
      _index = targetIndex ?? 0;
      if (_pageController.hasClients) {
        _pageController.jumpToPage(_index);
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _syncAspectRatioForCurrentImage();
        _scrollThumbnailIntoView(_index);
        _preloadAdjacentImages(_index);
      });
    } else if (targetIndex != null &&
        targetIndex != oldWidget.selectedIndex &&
        targetIndex != _index) {
      _index = targetIndex;
      _syncAspectRatioForCurrentImage();
      if (_pageController.hasClients) {
        _pageController.animateToPage(
          targetIndex,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
        );
      }
      _scrollThumbnailIntoView(targetIndex);
      _preloadAdjacentImages(targetIndex);
    } else if (widget.images.isNotEmpty && _index >= widget.images.length) {
      _index = widget.images.length - 1;
      _syncAspectRatioForCurrentImage();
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
    for (final (stream, listener) in _activeStreamListeners) {
      stream.removeListener(listener);
    }
    _activeStreamListeners.clear();
    _pageController.dispose();
    _thumbScrollController.dispose();
    super.dispose();
  }

  void _syncAspectRatioForCurrentImage() {
    final images = widget.images;
    if (images.isEmpty) {
      if (_currentAspectRatio != widget.aspectRatio && mounted) {
        setState(() => _currentAspectRatio = widget.aspectRatio);
      }
      return;
    }
    final safeIdx = _index.clamp(0, images.length - 1);
    final url = images[safeIdx].trim();
    if (url.isEmpty) return;

    final cached = _resolvedAspectRatios[url];
    if (cached != null) {
      if ((cached - _currentAspectRatio).abs() > 0.005 && mounted) {
        setState(() => _currentAspectRatio = cached);
      }
      return;
    }
    _resolveAspectRatio(url);
  }

  void _resolveAspectRatio(String rawUrl) {
    final url = rawUrl.trim();
    if (url.isEmpty ||
        _resolvedAspectRatios.containsKey(url) ||
        _resolvingUrls.contains(url) ||
        !mounted) {
      return;
    }

    _resolvingUrls.add(url);
    try {
      final provider = CachedNetworkImageProvider(
        url,
        cacheManager: AppImageCacheManager.instance,
      );
      final stream = provider.resolve(const ImageConfiguration());
      late final ImageStreamListener listener;
      listener = ImageStreamListener(
        (imageInfo, _) {
          stream.removeListener(listener);
          _activeStreamListeners.removeWhere((e) => identical(e.$2, listener));
          _resolvingUrls.remove(url);

          final w = imageInfo.image.width;
          final h = imageInfo.image.height;
          if (w <= 0 || h <= 0) return;

          final clamped = (w / h).clamp(_minAspectRatio, _maxAspectRatio);
          _resolvedAspectRatios[url] = clamped;

          if (!mounted) return;
          final images = widget.images;
          if (images.isEmpty) return;
          final activeUrl = images[_index.clamp(0, images.length - 1)].trim();
          if (activeUrl == url &&
              (clamped - _currentAspectRatio).abs() > 0.005) {
            setState(() => _currentAspectRatio = clamped);
          }
        },
        onError: (_, _) {
          stream.removeListener(listener);
          _activeStreamListeners.removeWhere((e) => identical(e.$2, listener));
          _resolvingUrls.remove(url);
        },
      );
      _activeStreamListeners.add((stream, listener));
      stream.addListener(listener);
    } catch (_) {
      _resolvingUrls.remove(url);
    }
  }

  void _preloadAdjacentImages(int current) {
    final images = widget.images;
    if (images.length <= 1 || !mounted) return;
    for (final candidate in <int>[current - 1, current + 1]) {
      if (candidate < 0 || candidate >= images.length) continue;
      final url = images[candidate].trim();
      if (url.isEmpty || _preloadedUrls.contains(url)) continue;
      _preloadedUrls.add(url);
      _resolveAspectRatio(url);
    }
  }

  String _heroTagFor(int index, String url) =>
      'product_gallery_${identityHashCode(this)}_${index}_${url.hashCode}';

  Color _imageSurfaceColor(BuildContext context) {
    return context.isDark ? const Color(0xFF1C1F23) : const Color(0xFFF3EDF1);
  }

  void _openFullScreenViewer(int initialIndex) {
    if (widget.images.isEmpty) return;
    HapticFeedback.lightImpact();
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        opaque: false,
        barrierColor: Colors.black.withValues(alpha: 0.96),
        transitionDuration: const Duration(milliseconds: 260),
        reverseTransitionDuration: const Duration(milliseconds: 220),
        pageBuilder: (ctx, anim, _) => _FullScreenImageViewer(
          images: widget.images,
          initialIndex: initialIndex,
          heroTagBuilder: _heroTagFor,
          onIndexChanged: (newIdx) {
            if (!mounted) return;
            if (newIdx != _index &&
                newIdx >= 0 &&
                newIdx < widget.images.length) {
              setState(() => _index = newIdx);
              if (_pageController.hasClients) {
                _pageController.jumpToPage(newIdx);
              }
              _syncAspectRatioForCurrentImage();
              _scrollThumbnailIntoView(newIdx);
              _preloadAdjacentImages(newIdx);
            }
          },
        ),
        transitionsBuilder: (ctx, anim, _, child) =>
            FadeTransition(opacity: anim, child: child),
      ),
    );
  }

  void _goToIndex(int index) {
    if (index == _index || index < 0 || index >= widget.images.length) return;
    HapticFeedback.selectionClick();
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  void _scrollThumbnailIntoView(int index) {
    if (!_thumbScrollController.hasClients) return;
    final viewport = _thumbScrollController.position.viewportDimension;
    final itemExtent = _thumbnailSize + _thumbnailSpacing;
    final target = (index * itemExtent) - (viewport / 2) + (_thumbnailSize / 2);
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

  @override
  Widget build(BuildContext context) {
    final images = widget.images;
    final hasMultiple = images.length > 1;
    final safeCount = math.max(1, images.length);
    final surfaceColor = _imageSurfaceColor(context);
    final topSafePadding = widget.useWaveBottom
        ? MediaQuery.of(context).padding.top + kToolbarHeight + 10
        : 14.0;
    final maxStripHeight =
        (_maxVisibleThumbnails * _thumbnailSize) +
        ((_maxVisibleThumbnails - 1) * _thumbnailSpacing);

    final galleryStack = ColoredBox(
      color: surfaceColor,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(
          begin: widget.aspectRatio / widget.heightScale,
          end: _currentAspectRatio / widget.heightScale,
        ),
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
        builder: (context, animatedRatio, child) {
          return AspectRatio(aspectRatio: animatedRatio, child: child);
        },
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Swipeable product photo (BoxFit.contain with adaptive height)
            PageView.builder(
              controller: _pageController,
              physics: hasMultiple
                  ? const BouncingScrollPhysics()
                  : const NeverScrollableScrollPhysics(),
              itemCount: safeCount,
              onPageChanged: (value) {
                setState(() {
                  _index = value;
                  if (value < images.length) {
                    final cached = _resolvedAspectRatios[images[value].trim()];
                    if (cached != null) {
                      _currentAspectRatio = cached;
                    }
                  }
                });
                _syncAspectRatioForCurrentImage();
                _scrollThumbnailIntoView(value);
                _preloadAdjacentImages(value);
              },
              itemBuilder: (ctx, idx) {
                if (images.isEmpty) {
                  return ColoredBox(
                    color: surfaceColor,
                    child: Center(
                      child: Icon(
                        Icons.image_outlined,
                        size: 48,
                        color: context.mutedForeground.withValues(alpha: 0.55),
                      ),
                    ),
                  );
                }

                final url = images[idx];
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _openFullScreenViewer(idx),
                  child: Hero(
                    tag: _heroTagFor(idx, url),
                    child: AppNetworkImage(
                      url: url,
                      fit: widget.useWaveBottom ? BoxFit.contain : BoxFit.cover,
                      alignment: Alignment.center,
                      filterQuality: FilterQuality.medium,
                      backgroundColor: surfaceColor,
                      loadingWidget: AppShimmer(
                        child: SkeletonBox(
                          borderRadius: 0,
                          color: surfaceColor,
                        ),
                      ),
                      errorWidget: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.broken_image_outlined,
                              size: 40,
                              color: context.mutedForeground.withValues(
                                alpha: 0.55,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'تعذر تحميل الصورة',
                              style: TextStyle(
                                color: context.mutedForeground,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),

            // Subtle top vignette keeps floating AppBar icons crisp on bright photos
            if (widget.useWaveBottom)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: topSafePadding + 16,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withValues(
                            alpha: context.isDark ? 0.34 : 0.18,
                          ),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              ),

            // Floating vertical thumbnail strip inside the gallery (bounded above the wave so it never clips)
            if (hasMultiple)
              PositionedDirectional(
                top: topSafePadding,
                end: 12,
                bottom: widget.useWaveBottom ? 34 : 16,
                child: Align(
                  alignment: AlignmentDirectional.topEnd,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: _thumbnailSize + 4,
                      maxHeight: maxStripHeight,
                    ),
                    child: ListView.separated(
                      key: const ValueKey('gallery_thumbnail_strip'),
                      controller: _thumbScrollController,
                      shrinkWrap: true,
                      scrollDirection: Axis.vertical,
                      physics: const BouncingScrollPhysics(),
                      padding: EdgeInsets.zero,
                      itemCount: images.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: _thumbnailSpacing),
                      itemBuilder: (ctx, idx) {
                        final isSelected = idx == _index;

                        return GestureDetector(
                          onTap: () => _goToIndex(idx),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            curve: Curves.easeOutCubic,
                            width: _thumbnailSize,
                            height: _thumbnailSize,
                            padding: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              color: context.isDark
                                  ? context.card.withValues(alpha: 0.85)
                                  : Colors.white.withValues(alpha: 0.88),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: isSelected
                                    ? context.primary
                                    : Colors.white.withValues(alpha: 0.80),
                                width: isSelected ? 2 : 1,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(
                                    alpha: isSelected ? 0.14 : 0.08,
                                  ),
                                  blurRadius: 8,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(9),
                              child: AppNetworkImage(
                                url: images[idx],
                                fit: BoxFit.cover,
                                backgroundColor: surfaceColor,
                                memCacheWidth: 200,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),

            // Optional Favorite Button (used when gallery is embedded standalone)
            if (widget.onFavorite != null)
              PositionedDirectional(
                top: 12,
                start: 12,
                child: Material(
                  color: context.isDark
                      ? Colors.black.withValues(alpha: 0.45)
                      : Colors.white.withValues(alpha: 0.92),
                  shape: const CircleBorder(),
                  child: InkWell(
                    onTap: widget.onFavorite!,
                    customBorder: const CircleBorder(),
                    child: SizedBox(
                      width: 38,
                      height: 38,
                      child: Icon(
                        widget.isFavorite
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        size: 20,
                        color: widget.isFavorite
                            ? const Color(0xFFEF4444)
                            : (context.isDark
                                  ? Colors.white
                                  : context.foreground),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );

    if (widget.useWaveBottom) {
      return RepaintBoundary(
        child: CustomPaint(
          foregroundPainter: _HeroGalleryWaveOverlayPainter(
            accentColor: context.primary,
            isDark: context.isDark,
          ),
          painter: _HeroGalleryWaveShadowPainter(
            accentColor: context.primary,
            backgroundColor: context.background,
            isDark: context.isDark,
          ),
          child: ClipPath(
            clipper: const _HeroGalleryWaveClipper(),
            child: galleryStack,
          ),
        ),
      );
    }

    return RepaintBoundary(
      child: ClipRRect(
        borderRadius:
            widget.borderRadius ?? BorderRadius.circular(widget.radius),
        child: galleryStack,
      ),
    );
  }
}

Path _buildHeroWaveCurve(Size size, {double yOffset = 0}) {
  final w = size.width;
  final h = size.height;
  return Path()
    ..moveTo(0, h + yOffset)
    ..cubicTo(
      w * 0.18,
      h - 36 + yOffset,
      w * 0.56,
      h - 22 + yOffset,
      w,
      h - 62 + yOffset,
    );
}

Path _buildHeroWaveClipPath(Size size) {
  final w = size.width;
  final h = size.height;
  return Path()
    ..lineTo(0, h)
    ..cubicTo(w * 0.18, h - 36, w * 0.56, h - 22, w, h - 62)
    ..lineTo(w, 0)
    ..close();
}

/// قصّة منحنية ناعمة أسفل معرض الصور مطابقة للصورة المرجعية (منخفضة يساراً وترتفع بانسيابية يميناً)
class _HeroGalleryWaveClipper extends CustomClipper<Path> {
  const _HeroGalleryWaveClipper();

  @override
  Path getClip(Size size) => _buildHeroWaveClipPath(size);

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

/// ظل ناعم وشريط لوني رفيع خلف المنحنى لإعطاء عمق فاخر بين الصورة والمعلومات
class _HeroGalleryWaveShadowPainter extends CustomPainter {
  final Color accentColor;
  final Color backgroundColor;
  final bool isDark;

  const _HeroGalleryWaveShadowPainter({
    required this.accentColor,
    required this.backgroundColor,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final shadowPath = _buildHeroWaveClipPath(size).shift(const Offset(0, 6));
    canvas.drawPath(
      shadowPath,
      Paint()
        ..color = Colors.black.withValues(alpha: isDark ? 0.28 : 0.08)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
    );

    // Subtle secondary accent ribbon peeking gently below the curved edge
    final ribbon = Path()
      ..moveTo(0, size.height)
      ..cubicTo(
        size.width * 0.18,
        size.height - 36,
        size.width * 0.56,
        size.height - 22,
        size.width,
        size.height - 62,
      )
      ..lineTo(size.width, size.height - 54)
      ..cubicTo(
        size.width * 0.56,
        size.height - 15,
        size.width * 0.18,
        size.height - 31,
        0,
        size.height + 5,
      )
      ..close();

    canvas.drawPath(
      ribbon,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            accentColor.withValues(alpha: isDark ? 0.18 : 0.10),
            accentColor.withValues(alpha: isDark ? 0.06 : 0.04),
            backgroundColor.withValues(alpha: 0.0),
          ],
        ).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(covariant _HeroGalleryWaveShadowPainter oldDelegate) =>
      oldDelegate.accentColor != accentColor ||
      oldDelegate.backgroundColor != backgroundColor ||
      oldDelegate.isDark != isDark;
}

/// خط إبراز رفيع جداً بمحاذاة حافة المنحنى لفصل الصورة عن الخلفية بنعومة
class _HeroGalleryWaveOverlayPainter extends CustomPainter {
  final Color accentColor;
  final bool isDark;

  const _HeroGalleryWaveOverlayPainter({
    required this.accentColor,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final curve = _buildHeroWaveCurve(size);
    canvas.drawPath(
      curve,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..color = isDark
            ? Colors.white.withValues(alpha: 0.16)
            : Colors.white.withValues(alpha: 0.85),
    );
  }

  @override
  bool shouldRepaint(covariant _HeroGalleryWaveOverlayPainter oldDelegate) =>
      oldDelegate.accentColor != accentColor || oldDelegate.isDark != isDark;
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
  static const double _thumbWidth = 48;
  static const double _thumbHeight = 60;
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
    final extent = _thumbWidth + _thumbGap;
    final target = (index * extent) - (viewport / 2) + (_thumbWidth / 2);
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
      curve: Curves.easeOutCubic,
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
    final hasMultiple = count > 1;
    final dragProgress = (_dragOffsetY.abs() / 280).clamp(0.0, 1.0);
    final bgOpacity = (1.0 - dragProgress * 0.65).clamp(0.35, 1.0);

    return Scaffold(
      backgroundColor: Colors.black.withValues(alpha: bgOpacity),
      body: SafeArea(
        child: Stack(
          children: [
            GestureDetector(
              onVerticalDragUpdate: _isCurrentZoomed
                  ? null
                  : _handleVerticalDragUpdate,
              onVerticalDragEnd: _isCurrentZoomed
                  ? null
                  : _handleVerticalDragEnd,
              child: Transform.translate(
                offset: Offset(0, _dragOffsetY),
                child: PageView.builder(
                  controller: _pageController,
                  physics: _isCurrentZoomed || !hasMultiple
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
                  if (hasMultiple)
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
                          fontFeatures: [FontFeature.tabularFigures()],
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
            if (hasMultiple && dragProgress < 0.25)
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
                            color: Colors.white.withValues(alpha: 0.72),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    SizedBox(
                      height: _thumbHeight,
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
                          return GestureDetector(
                            onTap: () => _goToPage(i),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              width: _thumbWidth,
                              height: _thumbHeight,
                              padding: const EdgeInsets.all(1.5),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(
                                  alpha: active ? 0.16 : 0.06,
                                ),
                                borderRadius: BorderRadius.circular(9),
                                border: Border.all(
                                  color: active
                                      ? Colors.white
                                      : Colors.white.withValues(alpha: 0.24),
                                  width: active ? 1.8 : 0.9,
                                ),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(7),
                                child: Opacity(
                                  opacity: active ? 1.0 : 0.6,
                                  child: AppNetworkImage(
                                    url: widget.images[i],
                                    fit: BoxFit.cover,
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

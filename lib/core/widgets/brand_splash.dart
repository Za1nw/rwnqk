import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:lottie/lottie.dart';

import '../../modules/auth/widgets/auth_blob_background.dart';
import '../constants/app_colors.dart';

/// Plays the bundled brand animation once while application startup runs,
/// and shows a bottom sweeping progress bar if startup takes longer.
class BrandSplash extends StatefulWidget {
  const BrandSplash({
    super.key,
    this.onRetry,
    this.onAnimationComplete,
    this.isLoading = true,
  });

  final VoidCallback? onRetry;
  final VoidCallback? onAnimationComplete;
  final bool isLoading;

  @override
  State<BrandSplash> createState() => _BrandSplashState();
}

class _BrandSplashState extends State<BrandSplash>
    with TickerProviderStateMixin {
  late final AnimationController _lottieController;
  late final AnimationController _barController;
  late final Ticker _lottieTicker;

  Duration? _lastLottieElapsed;
  bool _lottieStarted = false;
  bool _lottieCompleted = false;
  bool _notifiedComplete = false;
  bool _reduceMotion = false;

  @override
  void initState() {
    super.initState();
    _lottieController = AnimationController(vsync: this);
    _lottieTicker = createTicker(_onLottieTick);
    _barController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1350),
    );
  }

  void _onLottieTick(Duration elapsed) {
    final duration = _lottieController.duration;
    if (duration == null || duration <= Duration.zero) return;

    final last = _lastLottieElapsed;
    _lastLottieElapsed = elapsed;
    if (last == null) {
      // Anchor the first tick at frame 0 so the opening stroke is never skipped.
      _lottieController.value = 0.0;
      return;
    }

    var delta = elapsed - last;
    // Clamp main-thread startup hitches (e.g. Firebase/plugin init or shader
    // warmup) so playback never jumps past the opening strokes to the middle.
    const maxFrameStep = Duration(milliseconds: 100);
    if (delta > maxFrameStep) {
      delta = maxFrameStep;
    }

    final nextValue =
        (_lottieController.value +
                delta.inMicroseconds / duration.inMicroseconds)
            .clamp(0.0, 1.0);
    _lottieController.value = nextValue;

    if (nextValue >= 1.0) {
      _lottieTicker.stop();
      _handleLottieCompleted();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion != _reduceMotion) {
      _reduceMotion = reduceMotion;
      if (_reduceMotion) {
        _barController.stop();
        _notifyAnimationComplete();
      }
    }
    _syncBarAnimation();
  }

  @override
  void didUpdateWidget(covariant BrandSplash oldWidget) {
    super.didUpdateWidget(oldWidget);
    // If the user retried after a failure, keep the brand visible and allow
    // the bottom loading bar immediately instead of replaying the intro.
    if (oldWidget.onRetry != null && widget.onRetry == null) {
      _lottieCompleted = true;
      _notifyAnimationComplete();
    }
    _syncBarAnimation();
  }

  void _handleLottieCompleted() {
    if (_lottieCompleted) return;
    if (mounted) {
      setState(() => _lottieCompleted = true);
    } else {
      _lottieCompleted = true;
    }
    _notifyAnimationComplete();
    _syncBarAnimation();
  }

  void _notifyAnimationComplete() {
    if (_notifiedComplete) return;
    _notifiedComplete = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        widget.onAnimationComplete?.call();
      }
    });
  }

  bool get _shouldShowLoadingBar =>
      !_reduceMotion &&
      widget.onRetry == null &&
      widget.isLoading &&
      _lottieCompleted;

  void _syncBarAnimation() {
    if (_shouldShowLoadingBar) {
      if (!_barController.isAnimating) {
        _barController.repeat();
      }
    } else if (_barController.isAnimating) {
      _barController.stop();
    }
  }

  @override
  void dispose() {
    _lottieTicker.dispose();
    _lottieController.dispose();
    _barController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final reduceMotion = _reduceMotion;
    final showStaticLogo = reduceMotion || widget.onRetry != null;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
          .copyWith(
            statusBarColor: Colors.transparent,
            systemNavigationBarColor: context.background,
          ),
      child: Scaffold(
        backgroundColor: context.background,
        body: AuthBlobBackground(
          child: SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 24,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 420),
                            child: AspectRatio(
                              aspectRatio: 2,
                              child: showStaticLogo
                                  ? Image.asset(
                                      isDark
                                          ? 'assets/logos/dark/Stacked Logo.png'
                                          : 'assets/logos/light/Stacked Logo.png',
                                      fit: BoxFit.contain,
                                      semanticLabel: 'رونقك',
                                    )
                                  : Semantics(
                                      label: 'رونقك',
                                      image: true,
                                      child: Lottie.asset(
                                        'assets/ronaq_splash_lottie.json',
                                        controller: _lottieController,
                                        fit: BoxFit.contain,
                                        repeat: false,
                                        delegates: isDark
                                            ? LottieDelegates(
                                                values: [
                                                  ValueDelegate.color(
                                                    const ['**'],
                                                    callback: (frameInfo) {
                                                      final c =
                                                          frameInfo.startValue;
                                                      if (c != null &&
                                                          c.computeLuminance() <
                                                              0.15) {
                                                        return const Color(
                                                          0xFFFCFCFC,
                                                        );
                                                      }
                                                      return c ??
                                                          const Color(
                                                            0xFFFCFCFC,
                                                          );
                                                    },
                                                  ),
                                                ],
                                              )
                                            : null,
                                        onLoaded: (composition) {
                                          if (_lottieStarted) return;
                                          _lottieStarted = true;
                                          _lottieController.duration =
                                              composition.duration;
                                          _lottieController.value = 0.0;
                                          _lastLottieElapsed = null;
                                          if (!_lottieTicker.isActive) {
                                            _lottieTicker.start();
                                          }
                                        },
                                      ),
                                    ),
                            ),
                          ),
                          if (widget.onRetry != null) ...[
                            const SizedBox(height: 24),
                            _SplashErrorCard(onRetry: widget.onRetry!),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  height: 3,
                  width: double.infinity,
                  child: _shouldShowLoadingBar
                      ? _SweepingProgressBar(
                          key: const ValueKey('splash_loading_bar'),
                          controller: _barController,
                        )
                      : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SplashErrorCard extends StatelessWidget {
  const _SplashErrorCard({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 340),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: context.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: context.border),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'تعذّر فتح رونقك. حاول مرة أخرى.',
              style: TextStyle(
                color: context.foreground,
                fontSize: 15,
                fontWeight: FontWeight.w600,
                height: 1.6,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: context.primary,
                  foregroundColor: context.primaryForeground,
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: onRetry,
                child: const Text('إعادة المحاولة'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SweepingProgressBar extends StatelessWidget {
  const _SweepingProgressBar({super.key, required this.controller});

  final AnimationController controller;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 3,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final totalWidth = constraints.maxWidth;
          final barWidth = (totalWidth * 0.30).clamp(72.0, 160.0);

          return ClipRect(
            child: ColoredBox(
              color: context.muted,
              child: AnimatedBuilder(
                animation: controller,
                builder: (context, _) {
                  final raw = controller.value;
                  final t = Curves.easeInOutCubic.transform(raw);
                  final startOffset = lerpDouble(-barWidth, totalWidth, t)!;

                  double opacity = 1.0;
                  if (raw < 0.12) {
                    opacity = (raw / 0.12).clamp(0.0, 1.0);
                  } else if (raw > 0.85) {
                    opacity = ((1.0 - raw) / 0.15).clamp(0.0, 1.0);
                  }

                  return Stack(
                    children: [
                      PositionedDirectional(
                        start: startOffset,
                        top: 0,
                        bottom: 0,
                        width: barWidth,
                        child: Opacity(
                          opacity: opacity,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(999),
                              color: context.primary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          );
        },
      ),
    );
  }
}

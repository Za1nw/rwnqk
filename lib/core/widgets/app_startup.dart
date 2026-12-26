import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../theme/light_theme.dart';
import 'brand_splash.dart';

/// Renders before plugins and the application provider container are ready.
class AppStartup extends StatefulWidget {
  const AppStartup({super.key, required this.initialize, this.onReady});

  final Future<Widget> Function() initialize;
  final VoidCallback? onReady;

  @override
  State<AppStartup> createState() => _AppStartupState();
}

class _AppStartupState extends State<AppStartup>
    with SingleTickerProviderStateMixin {
  late final AnimationController _exitController;
  late final Animation<double> _exitOpacity;
  late final Animation<double> _exitScale;

  Widget? _app;
  bool _loading = true;
  bool _animationComplete = false;
  bool _exitStarted = false;
  bool _splashDismissed = false;
  bool _notifiedReady = false;

  bool get _isReady => _app != null && _animationComplete;

  @override
  void initState() {
    super.initState();
    _exitController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    )..addStatusListener(_handleExitStatus);

    final curved = CurvedAnimation(
      parent: _exitController,
      curve: Curves.easeInOutCubic,
    );
    _exitOpacity = Tween<double>(begin: 1.0, end: 0.0).animate(curved);
    _exitScale = Tween<double>(begin: 1.0, end: 1.035).animate(curved);

    if (WidgetsBinding
        .instance
        .platformDispatcher
        .accessibilityFeatures
        .disableAnimations) {
      _animationComplete = true;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _initialize();
    });
  }

  @override
  void dispose() {
    _exitController.removeStatusListener(_handleExitStatus);
    _exitController.dispose();
    super.dispose();
  }

  Future<void> _initialize() async {
    try {
      final app = await widget.initialize();
      if (!mounted) return;
      setState(() => _app = app);
      _maybeStartExitTransition();
    } catch (error, stackTrace) {
      if (mounted) setState(() => _loading = false);
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'application startup',
          context: ErrorDescription('while preparing the application'),
        ),
      );
    }
  }

  void _handleAnimationComplete() {
    if (!mounted || _animationComplete) return;
    setState(() => _animationComplete = true);
    _maybeStartExitTransition();
  }

  void _maybeStartExitTransition() {
    if (!_isReady || _exitStarted) return;
    _exitStarted = true;

    final disableAnimations = WidgetsBinding
        .instance
        .platformDispatcher
        .accessibilityFeatures
        .disableAnimations;

    if (disableAnimations) {
      setState(() => _splashDismissed = true);
      _maybeNotifyReady();
      return;
    }

    // Wait one post-frame so _app completes its initial build/layout before
    // the exit fade+scale begins, preventing frame-hitch skips.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _splashDismissed) return;
      _exitController.forward(from: 0.0);
    });
  }

  void _handleExitStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed || !mounted) return;
    setState(() => _splashDismissed = true);
    _maybeNotifyReady();
  }

  void _maybeNotifyReady() {
    if (_isReady && !_notifiedReady) {
      _notifiedReady = true;
      widget.onReady?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      textDirection: TextDirection.rtl,
      children: [
        if (_isReady) KeyedSubtree(key: const ValueKey('ready'), child: _app!),
        if (!_splashDismissed)
          IgnorePointer(
            ignoring: _isReady,
            child: ExcludeSemantics(
              excluding: _isReady,
              child: FadeTransition(
                opacity: _exitOpacity,
                child: ScaleTransition(
                  scale: _exitScale,
                  child: MaterialApp(
                    key: const ValueKey('splash'),
                    debugShowCheckedModeBanner: false,
                    theme: lightTheme,
                    themeMode: ThemeMode.light,
                    locale: const Locale('ar'),
                    supportedLocales: const [Locale('ar')],
                    localizationsDelegates:
                        GlobalMaterialLocalizations.delegates,
                    home: BrandSplash(
                      isLoading: _loading,
                      onAnimationComplete: _handleAnimationComplete,
                      onRetry: _loading
                          ? null
                          : () {
                              if (_loading) return;
                              setState(() {
                                _loading = true;
                                _animationComplete = true;
                              });
                              _initialize();
                            },
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

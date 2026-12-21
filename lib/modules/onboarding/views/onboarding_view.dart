import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/routing/app_nav.dart';
import 'package:rwnaqk_frontend/core/services/auth/providers/auth_session_providers.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/widgets/app_button.dart';
import 'package:rwnaqk_frontend/core/widgets/app_toggles.dart';
import 'package:rwnaqk_frontend/modules/onboarding/controllers/onboarding_service.dart';
import 'package:rwnaqk_frontend/modules/onboarding/providers/onboarding_providers.dart';
import 'package:rwnaqk_frontend/routes/app_routes.dart';

/// شاشة التهيئة الترحيبية [OnboardingScreen] بتصميم القوس البوتيكي وحركة انتقال ثلاثية الأبعاد 3D.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  late final PageController _pageCtrl;
  int _pageIndex = 0;
  bool _didPrecache = false;

  @override
  void initState() {
    super.initState();
    _pageCtrl = PageController();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_didPrecache) return;
    _didPrecache = true;

    final slides = ref.read(onboardingServiceProvider).slides;
    for (final slide in slides) {
      for (final path in [slide.lightImageAsset, slide.darkImageAsset]) {
        precacheImage(
          ResizeImage.resizeIfNeeded(1024, null, AssetImage(path)),
          context,
        );
      }
    }

    for (final logoPath in const [
      'assets/logos/light/Primary Logo.png',
      'assets/logos/dark/Primary Logo.png',
    ]) {
      precacheImage(AssetImage(logoPath), context);
    }
  }

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  void _onPageChanged(int index) {
    if (!mounted) return;
    setState(() {
      _pageIndex = index;
    });
  }

  void _onSkip() {
    _onGetStarted();
  }

  void _onNext(bool isLast) {
    if (isLast) {
      _onGetStarted();
      return;
    }

    _pageCtrl.nextPage(
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
    );
  }

  void _onGetStarted() {
    unawaited(
      ref.read(onboardingCompletionProvider.notifier).completeOnboarding(),
    );

    final session = ref.read(authSessionProvider);
    final destination = (session.isAuthenticated || session.isGuest)
        ? AppRoutes.main
        : AppRoutes.login;

    AppNav.offAllNamed(destination);
  }

  void _onHaveAccount() {
    unawaited(
      ref.read(onboardingCompletionProvider.notifier).completeOnboarding(),
    );
    AppNav.toNamed(AppRoutes.login);
  }

  @override
  Widget build(BuildContext context) {
    final service = ref.watch(onboardingServiceProvider);
    final slides = service.slides;
    final isLast = service.isLastPage(
      currentIndex: _pageIndex,
      totalSlides: slides.length,
    );
    final isDark = context.isDark;
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    return Scaffold(
      backgroundColor: context.background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final w = constraints.maxWidth;
            final h = constraints.maxHeight;
            final isLandscape = w > h && w >= 480;
            final hPadding = w >= 720 ? 36.0 : 22.0;

            return Column(
              children: [
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: hPadding,
                    vertical: isLandscape ? 4 : 10,
                  ),
                  child: _TopHeader(isLast: isLast, onSkip: _onSkip),
                ),
                Expanded(
                  child: PageView.builder(
                    controller: _pageCtrl,
                    onPageChanged: _onPageChanged,
                    itemCount: slides.length,
                    clipBehavior: Clip.none,
                    physics: const BouncingScrollPhysics(),
                    itemBuilder: (context, index) {
                      final slideWidget = _ArchOnboardingSlide(
                        slide: slides[index],
                        isDark: isDark,
                      );

                      return AnimatedBuilder(
                        animation: _pageCtrl,
                        child: slideWidget,
                        builder: (context, child) {
                          double diff = 0.0;
                          if (_pageCtrl.hasClients &&
                              _pageCtrl.position.haveDimensions) {
                            diff =
                                (_pageCtrl.page ??
                                    _pageIndex.toDouble()) -
                                index;
                          } else {
                            diff = (_pageIndex - index).toDouble();
                          }

                          final clamped = diff.clamp(-1.0, 1.0);
                          final absDiff = clamped.abs();
                          final rtlSign = isRtl ? -1.0 : 1.0;

                          final scale = (1.0 - (absDiff * 0.12))
                              .clamp(0.88, 1.0);
                          final rotationY =
                              clamped * -0.35 * rtlSign;
                          final translationX =
                              clamped * 24.0 * rtlSign;
                          final opacity = (1.0 - (absDiff * 0.35))
                              .clamp(0.5, 1.0);

                          final matrix = Matrix4.identity()
                            ..setEntry(3, 2, 0.0014)
                            ..multiply(
                              Matrix4.translationValues(
                                translationX,
                                0.0,
                                0.0,
                              ),
                            )
                            ..multiply(Matrix4.rotationY(rotationY))
                            ..multiply(
                              Matrix4.diagonal3Values(
                                scale,
                                scale,
                                1.0,
                              ),
                            );

                          return Transform(
                            transform: matrix,
                            alignment: Alignment.center,
                            child: Opacity(
                              opacity: opacity,
                              child: child,
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    hPadding,
                    isLandscape ? 4 : 10,
                    hPadding,
                    isLandscape ? 8 : 20,
                  ),
                  child: _BottomControls(
                    pageIndex: _pageIndex,
                    totalSlides: slides.length,
                    isLast: isLast,
                    isCompact: isLandscape,
                    onNext: () => _onNext(isLast),
                    onHaveAccount: _onHaveAccount,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _TopHeader extends StatelessWidget {
  final bool isLast;
  final VoidCallback onSkip;

  const _TopHeader({required this.isLast, required this.onSkip});

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;

    return Row(
      children: [
        const AppToggles(alignment: Alignment.centerLeft, enableShadow: false),
        const SizedBox(width: 8),
        Expanded(
          child: Center(
            child: IndexedStack(
              index: isDark ? 1 : 0,
              alignment: Alignment.center,
              children: [
                Image.asset(
                  'assets/logos/light/Primary Logo.png',
                  height: 34,
                  fit: BoxFit.contain,
                  gaplessPlayback: true,
                  errorBuilder: (_, _, _) => Text(
                    Tk.onboardingTitle.tr,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: context.primary,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      fontFamily: 'Cairo',
                    ),
                  ),
                ),
                Image.asset(
                  'assets/logos/dark/Primary Logo.png',
                  height: 34,
                  fit: BoxFit.contain,
                  gaplessPlayback: true,
                  errorBuilder: (_, _, _) => Text(
                    Tk.onboardingTitle.tr,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: context.primary,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      fontFamily: 'Cairo',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        if (!isLast)
          TextButton(
            onPressed: onSkip,
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 36),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(999),
                side: BorderSide(
                  color: context.border.withValues(alpha: 0.6),
                ),
              ),
              backgroundColor: context.card.withValues(
                alpha: isDark ? 0.6 : 0.9,
              ),
              foregroundColor: context.mutedForeground,
            ),
            child: Text(
              Tk.onboardingSkip.tr,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                fontFamily: 'Cairo',
              ),
            ),
          )
        else
          const SizedBox(width: 56),
      ],
    );
  }
}

class _ArchOnboardingSlide extends StatelessWidget {
  final OnboardingSlide slide;
  final bool isDark;

  const _ArchOnboardingSlide({
    required this.slide,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    // Use the constructor parameter directly - no context.isDark queries
    // This prevents image flicker/disappear when switching between light/dark modes
    final bool useDark = isDark;

    return LayoutBuilder(
      builder: (context, constraints) {
        final available = constraints.maxHeight;
        final isLandscape =
            constraints.maxWidth > available && constraints.maxWidth >= 480;
        final isCompact = available < 460;
        final titleSize = isLandscape ? 23.0 : (isCompact ? 24.0 : 26.0);
        final subtitleSize = isLandscape ? 14.5 : (isCompact ? 15.0 : 16.0);
        final gapAfterImage = isCompact ? 12.0 : 18.0;
        final bottomGap = isCompact ? 10.0 : 20.0;

        final imageWidget = IndexedStack(
          index: useDark ? 1 : 0,
          alignment: Alignment.center,
          sizing: StackFit.expand,
          children: [
            Image.asset(
              slide.lightImageAsset,
              fit: BoxFit.contain,
              cacheWidth: 1024,
              gaplessPlayback: true,
            ),
            Image.asset(
              slide.darkImageAsset,
              fit: BoxFit.contain,
              cacheWidth: 1024,
              gaplessPlayback: true,
            ),
          ],
        );

        final textWidget = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment:
              isLandscape ? CrossAxisAlignment.start : CrossAxisAlignment.center,
          children: [
            Text(
              slide.titleKey.tr,
              textAlign: isLandscape ? TextAlign.start : TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: useDark ? Colors.white : const Color(0xFF1A1018),
                fontSize: titleSize,
                fontWeight: FontWeight.w800,
                fontFamily: 'Cairo',
                height: 1.3,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              slide.subtitleKey.tr,
              textAlign: isLandscape ? TextAlign.start : TextAlign.center,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: useDark
                    ? Colors.white.withValues(alpha: 0.72)
                    : const Color(0xFF5A5258),
                fontSize: subtitleSize,
                fontWeight: FontWeight.w500,
                fontFamily: 'Cairo',
                height: 1.55,
              ),
            ),
          ],
        );

        if (isLandscape) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
            child: Row(
              children: [
                Expanded(
                  flex: 5,
                  child: imageWidget,
                ),
                const SizedBox(width: 24),
                Expanded(
                  flex: 5,
                  child: Center(
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      child: textWidget,
                    ),
                  ),
                ),
              ],
            ),
          );
        }

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: imageWidget,
                ),
              ),
              SizedBox(height: gapAfterImage),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: textWidget,
              ),
              SizedBox(height: bottomGap),
            ],
          ),
        );
      },
    );
  }
}

class _BottomControls extends StatelessWidget {
  final int pageIndex;
  final int totalSlides;
  final bool isLast;
  final bool isCompact;
  final VoidCallback onNext;
  final VoidCallback onHaveAccount;

  const _BottomControls({
    required this.pageIndex,
    required this.totalSlides,
    required this.isLast,
    required this.isCompact,
    required this.onNext,
    required this.onHaveAccount,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final activeColor = isDark ? BrandColors.gold : BrandColors.burgundy;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(totalSlides, (i) {
            final active = i == pageIndex;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
              margin: const EdgeInsetsDirectional.only(end: 6),
              width: active ? 24 : 8,
              height: 8,
              decoration: BoxDecoration(
                color: active
                    ? activeColor
                    : context.border.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(999),
              ),
            );
          }),
        ),
        SizedBox(height: isCompact ? 8 : 14),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: AppButton(
            text: (isLast ? Tk.onboardingGetStarted : Tk.onboardingNext).tr,
            onPressed: onNext,
            enableShadow: true,
          ),
        ),
        SizedBox(height: isCompact ? 2 : 6),
        TextButton(
          onPressed: onHaveAccount,
          style: TextButton.styleFrom(
            foregroundColor: context.mutedForeground,
            minimumSize: isCompact ? const Size(0, 32) : null,
            tapTargetSize:
                isCompact ? MaterialTapTargetSize.shrinkWrap : null,
            padding: EdgeInsets.symmetric(
              horizontal: 12,
              vertical: isCompact ? 4 : 6,
            ),
          ),
          child: Text(
            Tk.onboardingHaveAccount.tr,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              fontFamily: 'Cairo',
            ),
          ),
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/modules/auth/widgets/auth_blob_background.dart';

/// Unified, keyboard-safe, responsive scaffold for all authentication screens.
///
/// Keeps an optional [topBar] (such as `AuthLogoBar`) pinned cleanly at the top
/// while vertically centering [child] in the remaining viewport height.
/// Uses `MainAxisAlignment.spaceBetween` inside `ConstrainedBox(minHeight: ...)`
/// so it never triggers intrinsic-dimension queries (safe with nested
/// `LayoutBuilder` widgets like the OTP split grid). On shorter viewports or
/// taller forms (like Register or when the keyboard opens), the screen scrolls
/// smoothly without overflow.
class AuthScaffold extends StatelessWidget {
  final Widget? topBar;
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double maxContentWidth;

  const AuthScaffold({
    super.key,
    this.topBar,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
    this.maxContentWidth = 480,
  });

  @override
  Widget build(BuildContext context) {
    final resolvedPadding = padding.resolve(Directionality.of(context));

    return Scaffold(
      backgroundColor: context.background,
      body: AuthBlobBackground(
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final minHeight =
                  (constraints.maxHeight - resolvedPadding.vertical).clamp(
                    0.0,
                    double.infinity,
                  );

              return SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: resolvedPadding,
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: maxContentWidth,
                      minHeight: minHeight,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        if (topBar != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 16),
                            child: topBar!,
                          )
                        else
                          const SizedBox.shrink(),
                        child,
                        const SizedBox(height: 16),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/theme/app_text_theme.dart';
import 'package:rwnaqk_frontend/core/widgets/app_toggles.dart';

/// Top bar pinned near the top of authentication screens:
/// official horizontal RWNAQK logo centered + theme/language toggles at top-end.
class AuthLogoBar extends StatelessWidget {
  final bool showToggles;
  final double logoWidth;

  const AuthLogoBar({
    super.key,
    this.showToggles = true,
    this.logoWidth = 150,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final logoAsset = isDark
        ? 'assets/logos/dark/Primary Logo.png'
        : 'assets/logos/light/Primary Logo.png';

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Image.asset(
              logoAsset,
              width: logoWidth,
              fit: BoxFit.contain,
              semanticLabel: 'RWNAQK',
              errorBuilder: (_, _, _) => Text(
                'رَوْنَقُك',
                style: AppTextTheme.cairo(
                  color: context.primary,
                  fontSize: 26,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
          if (showToggles)
            const PositionedDirectional(
              top: 0,
              end: 0,
              child: AppToggles(
                alignment: Alignment.centerRight,
                enableShadow: false,
                buttonSize: 34,
              ),
            ),
        ],
      ),
    );
  }
}

/// Shared title & short subtitle block for all RWNAQK authentication screens.
/// Aligned to reading start (right in Arabic RTL, left in English LTR).
/// Optionally renders [AuthLogoBar] above when [includeLogoBar] is true.
class AuthHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool includeLogoBar;
  final bool showToggles;
  final double logoWidth;

  const AuthHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.includeLogoBar = false,
    this.showToggles = true,
    this.logoWidth = 150,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (includeLogoBar) ...[
          AuthLogoBar(showToggles: showToggles, logoWidth: logoWidth),
          const SizedBox(height: 32),
        ],
        Text(
          title,
          textAlign: TextAlign.start,
          style: AppTextTheme.cairo(
            fontSize: 23,
            fontWeight: FontWeight.w900,
            color: context.foreground,
            height: 1.25,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          subtitle,
          textAlign: TextAlign.start,
          style: AppTextTheme.cairo(
            fontSize: 13.5,
            fontWeight: FontWeight.w500,
            color: context.mutedForeground,
            height: 1.4,
          ),
        ),
      ],
    );
  }
}

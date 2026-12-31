import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/theme/app_text_theme.dart';
import 'package:rwnaqk_frontend/core/widgets/app_button.dart';

/// Primary solid CTA button for authentication screens (48–52 dp height, 13 dp radius).
class AuthPrimaryButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool isLoading;

  const AuthPrimaryButton({
    super.key,
    required this.text,
    required this.onPressed,
    this.icon,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    return AppButton(
      text: text,
      icon: icon,
      isLoading: isLoading,
      height: 50,
      borderRadius: 13,
      enableShadow: false,
      onPressed: onPressed,
    );
  }
}

/// Prominent outlined secondary action button (e.g. "Create new account").
class AuthSecondaryButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final IconData? icon;

  const AuthSecondaryButton({
    super.key,
    required this.text,
    required this.onPressed,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return AppButton(
      text: text,
      icon: icon,
      outlined: true,
      height: 50,
      borderRadius: 13,
      enableShadow: false,
      onPressed: onPressed,
    );
  }
}

/// Subtle, compact action for browsing the store as a guest.
/// Visually less prominent than both primary Sign In and secondary Create Account.
class AuthGuestButton extends StatelessWidget {
  final String text;
  final VoidCallback onPressed;

  const AuthGuestButton({
    super.key,
    required this.text,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: TextButton.icon(
        onPressed: () {
          HapticFeedback.lightImpact();
          onPressed();
        },
        style: TextButton.styleFrom(
          foregroundColor: context.mutedForeground,
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        icon: Icon(
          Icons.explore_outlined,
          size: 18,
          color: context.mutedForeground,
        ),
        label: Text(
          text,
          style: AppTextTheme.cairo(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: context.mutedForeground,
          ),
        ),
      ),
    );
  }
}

/// Horizontal divider with a centered concise label (e.g. "Don't have an account?").
class AuthFormDivider extends StatelessWidget {
  final String label;

  const AuthFormDivider({
    super.key,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    final dividerColor = context.border.withValues(alpha: 0.9);
    return Row(
      children: [
        Expanded(child: Divider(color: dividerColor, height: 1, thickness: 1)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            label,
            style: AppTextTheme.cairo(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: context.mutedForeground,
            ),
          ),
        ),
        Expanded(child: Divider(color: dividerColor, height: 1, thickness: 1)),
      ],
    );
  }
}

/// Simple flat single-level container used to frame auth form fields cleanly.
class AuthFormCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const AuthFormCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: context.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.border, width: 1),
      ),
      child: child,
    );
  }
}

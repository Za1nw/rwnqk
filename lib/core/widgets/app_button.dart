import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/constants/app_dimensions.dart';
import 'package:rwnaqk_frontend/core/theme/app_text_theme.dart';

/// زر رَوْنَقُك الملكي الموحد مع ضغط مادي فوري (Boutique Tactile Action Button)
/// مصمم وفق هوية المتجر الراقية:
/// - مظهر مسطح ونقي بدون تدرجات أو ظلال اصطناعية
/// - استجابة واضحة لضغط المستخدم
/// - تدرجات لونية ملكية متناسقة في الوضعين الفاتح والداكن
/// - دعم الأيقونة، التحميل، والحالة المفرغة (Outlined)
/// - حماية كاملة من فيض النصوص (Zero Overflow)
class AppButton extends StatefulWidget {
  final String text;
  final VoidCallback? onPressed;

  final IconData? icon;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final bool outlined;
  final double height;
  final bool isLoading;
  final double borderRadius;
  final bool enableShadow;

  const AppButton({
    super.key,
    required this.text,
    required this.onPressed,
    this.icon,
    this.backgroundColor,
    this.foregroundColor,
    this.outlined = false,
    this.height = 50,
    this.isLoading = false,
    this.borderRadius = AppDimensions.radius16,
    this.enableShadow = true,
  });

  @override
  State<AppButton> createState() => _AppButtonState();
}

class _AppButtonState extends State<AppButton> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    final defaultBg = widget.outlined
        ? Colors.transparent
        : (widget.backgroundColor ?? (isDark ? BrandColors.gold : BrandColors.burgundy));

    final defaultFg = widget.outlined
        ? (widget.foregroundColor ?? (isDark ? BrandColors.gold : BrandColors.burgundy))
        : (widget.foregroundColor ?? (isDark ? const Color(0xFF1E0A17) : Colors.white));

    final bool isActionable = widget.onPressed != null && !widget.isLoading;
    // إزالة shadow للظهر المسطح (Flat appearance - no glow effects)
    final bool showShadow = false;

    return GestureDetector(
      onTapDown: isActionable ? (_) => setState(() => _isPressed = true) : null,
      onTapUp: isActionable ? (_) => setState(() => _isPressed = false) : null,
      onTapCancel: isActionable
          ? () => setState(() => _isPressed = false)
          : null,
      child: AnimatedScale(
        scale: (!reduceMotion && _isPressed && isActionable) ? 0.96 : 1.0,
        duration: reduceMotion
            ? Duration.zero
            : const Duration(milliseconds: 120),
        curve: Curves.easeOutCubic,
        child: Container(
          height: widget.height,
          width: double.infinity,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.borderRadius),
            color: defaultBg,
            // إزالة gradient للظهر المسطح
          ),
          child: ElevatedButton(
            onPressed: !isActionable
                ? null
                : () {
                    HapticFeedback.lightImpact();
                    widget.onPressed!();
                  },
            style: ElevatedButton.styleFrom(
              backgroundColor: defaultBg,
              elevation: 0,
              shadowColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(widget.borderRadius),
                side: widget.outlined
                    ? BorderSide(color: defaultFg, width: 1.2)
                    : BorderSide.none,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 10),
            ),
            child: widget.isLoading
                ? SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      valueColor: AlwaysStoppedAnimation<Color>(defaultFg),
                      backgroundColor: defaultBg.withValues(alpha: 0.2),
                    ),
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (widget.icon != null) ...[
                        Icon(widget.icon, size: 17, color: defaultFg),
                        const SizedBox(width: 5),
                      ],
                      Flexible(
                        child: Text(
                          widget.text,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: AppTextTheme.cairo(
                            fontWeight: FontWeight.w800,
                            fontSize: 13.5,
                            color: defaultFg,
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

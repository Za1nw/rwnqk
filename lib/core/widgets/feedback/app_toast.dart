import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/routing/app_nav.dart';
import 'package:rwnaqk_frontend/core/theme/app_text_theme.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';

/// أنواع إشعارات وتنبيهات تطبيق رَوْنَقُك الملكي
enum RawnaqkToastType { success, error, warning, info, copied }

/// موضع ظهور الإشعار (أعلى أو أسفل الشاشة)
enum RawnaqkToastPosition { top, bottom }

/// المكون الموحد لتقديم تجربة إشعارات وتنبيهات فاخرة وخاصة بتطبيق "رَوْنَقُك"
/// استبدال كامل للـ Snackbars الافتراضية بمظهر ملوكي يعكس هوية المتجر
abstract final class RawnaqkToast {
  const RawnaqkToast._();

  static Timer? _topToastTimer;
  static OverlayEntry? _topToastEntry;

  /// عرض إشعار نجاح ملكي (Emerald & Luxury Gold)
  static void success(
    String message, {
    String? title,
    Duration duration = const Duration(milliseconds: 3200),
    VoidCallback? onAction,
    String? actionLabel,
    RawnaqkToastPosition position = RawnaqkToastPosition.top,
  }) {
    show(
      message: message,
      title: title ?? Tk.commonSuccess.tr,
      type: RawnaqkToastType.success,
      duration: duration,
      onAction: onAction,
      actionLabel: actionLabel,
      position: position,
    );
  }

  /// عرض إشعار خطأ / تنبيه حرج (Ruby Crimson & Royal Burgundy)
  static void error(
    String message, {
    String? title,
    Duration duration = const Duration(milliseconds: 3800),
    VoidCallback? onAction,
    String? actionLabel,
    RawnaqkToastPosition position = RawnaqkToastPosition.top,
  }) {
    show(
      message: message,
      title: title ?? Tk.commonError.tr,
      type: RawnaqkToastType.error,
      duration: duration,
      onAction: onAction,
      actionLabel: actionLabel,
      position: position,
    );
  }

  /// عرض تحذير ذهبي (Radiant Amber Gold)
  static void warning(
    String message, {
    String? title,
    Duration duration = const Duration(milliseconds: 3400),
    VoidCallback? onAction,
    String? actionLabel,
    RawnaqkToastPosition position = RawnaqkToastPosition.top,
  }) {
    show(
      message: message,
      title: title ?? 'تنبيه',
      type: RawnaqkToastType.warning,
      duration: duration,
      onAction: onAction,
      actionLabel: actionLabel,
      position: position,
    );
  }

  /// عرض معلومة أو إشعار عام من رَوْنَقُك (Royal Burgundy & Gold Sparkle)
  static void info(
    String message, {
    String? title,
    Duration duration = const Duration(milliseconds: 3000),
    VoidCallback? onAction,
    String? actionLabel,
    RawnaqkToastPosition position = RawnaqkToastPosition.top,
  }) {
    show(
      message: message,
      title: title ?? 'إشعار رَوْنَقُك',
      type: RawnaqkToastType.info,
      duration: duration,
      onAction: onAction,
      actionLabel: actionLabel,
      position: position,
    );
  }

  /// إشعار نسخ سريع وأنيق (Copied to Clipboard)
  static void copied({
    String? message,
    String? title,
    Duration duration = const Duration(milliseconds: 2400),
    RawnaqkToastPosition position = RawnaqkToastPosition.top,
  }) {
    show(
      message: message ?? Tk.commonCopied.tr,
      title: title ?? 'تم النسخ بنجاح',
      type: RawnaqkToastType.copied,
      duration: duration,
      position: position,
    );
  }

  /// إغلاق أي إشعار حالي
  static void closeCurrent() {
    _topToastTimer?.cancel();
    _topToastTimer = null;
    _topToastEntry?.remove();
    _topToastEntry = null;
    final messenger = appScaffoldMessengerKey.currentState;
    messenger
      ?..hideCurrentSnackBar()
      ..hideCurrentMaterialBanner();
  }

  static void _showTopOverlay(Widget content, Duration duration) {
    final overlay = AppNav.overlay;
    if (overlay == null) return;

    final entry = OverlayEntry(
      builder: (context) => Positioned(
        top: 0,
        left: 0,
        right: 0,
        child: SafeArea(
          bottom: false,
          child: Material(
            color: Colors.transparent,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: content,
            ),
          ),
        ),
      ),
    );
    _topToastEntry = entry;
    overlay.insert(entry);
    _topToastTimer = Timer(duration, closeCurrent);
  }

  /// إشعار كبسولة عائم وصغير للأحداث السريعة (Micro Pill Toast)
  static void pill(
    String message, {
    IconData icon = Icons.check_circle_outline_rounded,
    Color? accentColor,
    Duration duration = const Duration(milliseconds: 2200),
    RawnaqkToastPosition position = RawnaqkToastPosition.top,
  }) {
    _triggerHaptic(RawnaqkToastType.success);
    closeCurrent();

    final messenger = appScaffoldMessengerKey.currentState;
    final content = RawnaqkPillToastCard(
      message: message,
      icon: icon,
      accentColor: accentColor,
    );
    if (position == RawnaqkToastPosition.top) {
      _showTopOverlay(content, duration);
    } else {
      messenger?.showSnackBar(
        SnackBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          behavior: SnackBarBehavior.floating,
          padding: EdgeInsets.zero,
          margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          duration: duration,
          content: content,
        ),
      );
    }
  }

  /// المحرك الأساسي لعرض الإشعار المخصص
  static void show({
    required String message,
    String? title,
    RawnaqkToastType type = RawnaqkToastType.info,
    Duration duration = const Duration(milliseconds: 3200),
    IconData? customIcon,
    VoidCallback? onAction,
    String? actionLabel,
    RawnaqkToastPosition position = RawnaqkToastPosition.top,
  }) {
    _triggerHaptic(type);
    closeCurrent();

    final messenger = appScaffoldMessengerKey.currentState;
    final content = RawnaqkToastCard(
      message: message,
      title: title,
      type: type,
      customIcon: customIcon,
      onAction: onAction,
      actionLabel: actionLabel,
      duration: duration,
    );
    if (position == RawnaqkToastPosition.top) {
      _showTopOverlay(content, duration);
    } else {
      messenger?.showSnackBar(
        SnackBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          behavior: SnackBarBehavior.floating,
          padding: EdgeInsets.zero,
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          duration: duration,
          content: content,
        ),
      );
    }
  }

  static void _triggerHaptic(RawnaqkToastType type) {
    try {
      switch (type) {
        case RawnaqkToastType.success:
          HapticFeedback.lightImpact();
          break;
        case RawnaqkToastType.error:
          HapticFeedback.heavyImpact();
          break;
        case RawnaqkToastType.warning:
          HapticFeedback.mediumImpact();
          break;
        case RawnaqkToastType.info:
          HapticFeedback.selectionClick();
          break;
        case RawnaqkToastType.copied:
          HapticFeedback.lightImpact();
          break;
      }
    } catch (_) {
      // إخفاق صامت في بيئات لا تدعم الهزاز
    }
  }
}

/// بطاقة الإشعار الملكية الكاملة
class RawnaqkToastCard extends StatelessWidget {
  final String message;
  final String? title;
  final RawnaqkToastType type;
  final IconData? customIcon;
  final VoidCallback? onAction;
  final String? actionLabel;
  final Duration duration;

  const RawnaqkToastCard({
    super.key,
    required this.message,
    this.title,
    this.type = RawnaqkToastType.info,
    this.customIcon,
    this.onAction,
    this.actionLabel,
    this.duration = const Duration(milliseconds: 3200),
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final visual = _resolveVisualTokens(context, isDark);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Container(
          decoration: BoxDecoration(
            color: visual.cardBackground,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: visual.borderColor, width: 1.2),
            boxShadow: [
              // ظل ناعم عميق بدون هالة لونية
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.42 : 0.10),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // شريط العلامة الملكية الرأسي
                    Container(
                      width: 4,
                      height: 40,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(4),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            visual.accentColor,
                            visual.accentColor.withValues(alpha: 0.5),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),

                    // أيقونة الجوهرة الملكية
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            visual.accentColor.withValues(
                              alpha: isDark ? 0.26 : 0.15,
                            ),
                            visual.accentColor.withValues(
                              alpha: isDark ? 0.10 : 0.04,
                            ),
                          ],
                        ),
                        border: Border.all(
                          color: visual.accentColor.withValues(
                            alpha: isDark ? 0.45 : 0.28,
                          ),
                          width: 1,
                        ),
                      ),
                      child: Center(
                        child: Icon(
                          customIcon ?? visual.icon,
                          color: visual.iconColor,
                          size: 21,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),

                    // نصوص الإشعار (العنوان + الرسالة)
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (title != null && title!.trim().isNotEmpty) ...[
                            Text(
                              title!,
                              style: AppTextTheme.cairo(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: visual.titleColor,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                          ],
                          Text(
                            message,
                            style: AppTextTheme.cairo(
                              fontSize: 12.0,
                              fontWeight: FontWeight.w500,
                              color: visual.messageColor,
                              height: 1.35,
                            ),
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),

                    // زر إجراء اختياري (مثل: تراجع، نسخ، عرض)
                    if (actionLabel != null && onAction != null) ...[
                      const SizedBox(width: 8),
                      InkWell(
                        onTap: () {
                          onAction!();
                          RawnaqkToast.closeCurrent();
                        },
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: visual.accentColor.withValues(
                              alpha: isDark ? 0.22 : 0.12,
                            ),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: visual.accentColor.withValues(alpha: 0.4),
                              width: 0.8,
                            ),
                          ),
                          child: Text(
                            actionLabel!,
                            style: AppTextTheme.cairo(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: visual.accentColor,
                            ),
                          ),
                        ),
                      ),
                    ],

                    // زر الإغلاق السريع
                    const SizedBox(width: 6),
                    GestureDetector(
                      onTap: () {
                        RawnaqkToast.closeCurrent();
                      },
                      behavior: HitTestBehavior.opaque,
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.08)
                              : visual.messageColor.withValues(alpha: 0.06),
                        ),
                        child: Icon(
                          Icons.close_rounded,
                          size: 15,
                          color: visual.messageColor.withValues(alpha: 0.8),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // مؤشر التوقيت الزمني الدقيق (Progress Bar)
              _ToastCountdownBar(
                duration: duration,
                accentColor: visual.accentColor,
              ),
            ],
          ),
        ),
      ),
    );
  }

  _ToastVisualTokens _resolveVisualTokens(BuildContext context, bool isDark) {
    final cardBg = isDark ? DarkColors.popover : LightColors.background;
    final titleColor = isDark ? DarkColors.foreground : LightColors.foreground;
    final messageColor = context.mutedForeground;

    switch (type) {
      case RawnaqkToastType.success:
        final accent = context.success;
        return _ToastVisualTokens(
          accentColor: accent,
          iconColor: accent,
          borderColor: accent.withValues(alpha: isDark ? 0.36 : 0.25),
          cardBackground: cardBg,
          titleColor: titleColor,
          messageColor: messageColor,
          icon: Icons.check_circle_outline_rounded,
        );

      case RawnaqkToastType.error:
        final accent = context.destructive;
        return _ToastVisualTokens(
          accentColor: accent,
          iconColor: accent,
          borderColor: accent.withValues(alpha: isDark ? 0.38 : 0.30),
          cardBackground: isDark ? cardBg : const Color(0xFFFFF9FA),
          titleColor: isDark ? titleColor : const Color(0xFF900B1B),
          messageColor: messageColor,
          icon: Icons.error_outline_rounded,
        );

      case RawnaqkToastType.warning:
        final accent = context.warning;
        return _ToastVisualTokens(
          accentColor: accent,
          iconColor: accent,
          borderColor: accent.withValues(alpha: isDark ? 0.38 : 0.30),
          cardBackground: isDark ? cardBg : const Color(0xFFFFFDF8),
          titleColor: isDark ? titleColor : LightColors.warning,
          messageColor: messageColor,
          icon: Icons.warning_amber_rounded,
        );

      case RawnaqkToastType.info:
        final accent = context.primary;
        return _ToastVisualTokens(
          accentColor: accent,
          iconColor: accent,
          borderColor: accent.withValues(alpha: isDark ? 0.34 : 0.22),
          cardBackground: cardBg,
          titleColor: isDark ? titleColor : LightColors.primary,
          messageColor: messageColor,
          icon: Icons.info_outline_rounded,
        );

      case RawnaqkToastType.copied:
        final accent = isDark ? DarkColors.primary : AppColors.gold;
        return _ToastVisualTokens(
          accentColor: accent,
          iconColor: accent,
          borderColor: accent.withValues(alpha: isDark ? 0.38 : 0.35),
          cardBackground: cardBg,
          titleColor: titleColor,
          messageColor: messageColor,
          icon: Icons.content_copy_rounded,
        );
    }
  }
}

/// شريط المؤشر الزمني التنازلي أسفل بطاقة الإشعار
class _ToastCountdownBar extends StatelessWidget {
  final Duration duration;
  final Color accentColor;

  const _ToastCountdownBar({required this.duration, required this.accentColor});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 2.4,
      width: double.infinity,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 1.0, end: 0.0),
        duration: duration,
        curve: Curves.linear,
        builder: (context, value, _) {
          return FractionallySizedBox(
            alignment: AlignmentDirectional.centerStart,
            widthFactor: value.clamp(0.0, 1.0),
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [accentColor, accentColor.withValues(alpha: 0.4)],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// بطاقة الكبسولة المصغرة العائمة (Pill Toast)
class RawnaqkPillToastCard extends StatelessWidget {
  final String message;
  final IconData icon;
  final Color? accentColor;

  const RawnaqkPillToastCard({
    super.key,
    required this.message,
    required this.icon,
    this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final color = accentColor ?? context.primary;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          decoration: BoxDecoration(
            color: isDark ? DarkColors.popover : LightColors.background,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: color.withValues(alpha: isDark ? 0.34 : 0.28),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.40 : 0.09),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: color.withValues(alpha: 0.15),
                ),
                child: Center(child: Icon(icon, size: 14, color: color)),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  message,
                  style: AppTextTheme.cairo(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: context.foreground,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// فئة مخصصة لحمل درجات ألوان الإشعار حسب الوضع الليلي والنهاري
class _ToastVisualTokens {
  final Color accentColor;
  final Color iconColor;
  final Color borderColor;
  final Color cardBackground;
  final Color titleColor;
  final Color messageColor;
  final IconData icon;

  const _ToastVisualTokens({
    required this.accentColor,
    required this.iconColor,
    required this.borderColor,
    required this.cardBackground,
    required this.titleColor,
    required this.messageColor,
    required this.icon,
  });
}

/// اسم بديل متوافق لسهولة الاستدعاء
typedef AppToast = RawnaqkToast;

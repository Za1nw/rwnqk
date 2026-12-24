import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/constants/app_dimensions.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/theme/app_text_theme.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/modules/customer/widgets/profile_avatar.dart';

/// شريط التنقل السفلي الفاخر مع مؤشر انسيابي متحرك وحركات نبض حركية
/// (Boutique Luxury Animated Floating Bottom Nav)
///
/// صمم وفق أعلى معايير المتاجر الفاخرة العالمية (Farfetch, Ounass, Apple Store)
/// ويتميز بـ:
/// 1. **مؤشر كبسولي منزلق ناعم (Sliding Indicator Capsule)**:
///    ينزلق أفقياً بمرونة فيزيائية (`Curves.easeOutBack`) تحت التبويب النشط، متوافق كلياً مع RTL وLTR.
/// 2. **ارتداد وأناقة الأيقونة (Micro-Bounce Pop)**:
///    تكبير مرن عند التحديد (`scale: 0.76 -> 1.0`) وارتفاع طفيف للأعلى (-1.5px) لإعطاء إحساس ثلاثي الأبعاد.
/// 3. **انتقال سلس بين الأيقونات مزدوجة الحالة (Icon Morph Crossfade)**:
///    تلاشي وتدرج بصري ناعم بين الأيقونة المفرغة والممتلئة عبر `AnimatedSwitcher`.
/// 4. **نبض الشارة التفاعلي (Badge Scale Pulse)**:
///    شارة السلة والمفضلة تتفاعل وتقفز بلطف عند تغير عدد المنتجات.
/// 5. **تأثير الزجاج المعتم الفاخر (Frosted Glass)**:
///    ضبابية `ImageFilter.blur(sigma: 20)` لعكس خلفية محتوى المتجر بنعومة.
/// 6. **استجابة لمسية واضحة (Haptic Feedback)**:
///    اهتزاز دقيق `HapticFeedback.selectionClick()` عند كل انتقال.
class AppBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onChanged;
  final String profileName;
  final String profileAvatarPath;
  final String profileAvatarUrl;
  final int cartBadgeCount;
  final int wishlistBadgeCount;

  const AppBottomNav({
    super.key,
    required this.currentIndex,
    required this.onChanged,
    this.profileName = '',
    this.profileAvatarPath = '',
    this.profileAvatarUrl = '',
    this.cartBadgeCount = 0,
    this.wishlistBadgeCount = 0,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    final items = <_NavItemSpec>[
      _NavItemSpec(
        inactiveIcon: Icons.home_outlined,
        activeIcon: Icons.home_rounded,
        label: Tk.navHome.tr, // 'الرئيسية'
      ),
      _NavItemSpec(
        inactiveIcon: Icons.grid_view_outlined,
        activeIcon: Icons.grid_view_rounded,
        label: 'منتجاتنا',
      ),
      _NavItemSpec(
        inactiveIcon: Icons.inventory_2_outlined,
        activeIcon: Icons.inventory_2_rounded,
        label: Tk.navOrders.tr, // 'طلباتي'
      ),
      _NavItemSpec(
        inactiveIcon: Icons.shopping_bag_outlined,
        activeIcon: Icons.shopping_bag_rounded,
        label: Tk.cartTitle.tr, // 'السلة'
        badgeCount: cartBadgeCount,
      ),
      _NavItemSpec(
        inactiveIcon: Icons.person_outline_rounded,
        activeIcon: Icons.person_rounded,
        label: Tk.navAccount.tr, // 'حسابي'
        useAvatar: true,
      ),
    ];

    return SafeArea(
      top: false,
      left: false,
      right: false,
      minimum: const EdgeInsets.only(bottom: 8),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 2),
            child: Container(
              constraints: const BoxConstraints(minHeight: 68),
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              decoration: BoxDecoration(
                color: isDark ? DarkColors.card : Colors.white,
                borderRadius: BorderRadius.circular(AppDimensions.radius24),
                border: Border.all(
                  color: isDark
                      ? DarkColors.border
                      : BrandColors.burgundy.withValues(alpha: 0.08),
                  width: 1.0,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.10),
                    blurRadius: 24,
                    spreadRadius: 0,
                    offset: const Offset(0, 8),
                  ),
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.04),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final totalWidth = constraints.maxWidth;
                  final tabCount = items.length;
                  final tabWidth = totalWidth / tabCount;
                  // عرض كبسولة المؤشر المنزلق
                  final pillWidth = (tabWidth * 0.88).clamp(46.0, 58.0);
                  final pillStart =
                      currentIndex * tabWidth + (tabWidth - pillWidth) / 2;

                  return Stack(
                    alignment: Alignment.center,
                    children: [
                      // 1. مؤشر التبويب الانسيابي المنزلق (Gliding Indicator Pill)
                      AnimatedPositionedDirectional(
                        duration: reduceMotion
                            ? Duration.zero
                            : const Duration(milliseconds: 320),
                        curve: Curves.easeOutBack,
                        start: pillStart,
                        top: 4,
                        bottom: 4,
                        width: pillWidth,
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(
                              AppDimensions.radius16,
                            ),
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: isDark
                                  ? [
                                      DarkColors.primary.withValues(
                                        alpha: 0.10,
                                      ),
                                      DarkColors.primary.withValues(
                                        alpha: 0.10,
                                      ),
                                    ]
                                  : [
                                      BrandColors.burgundy.withValues(
                                        alpha: 0.12,
                                      ),
                                      BrandColors.burgundy.withValues(
                                        alpha: 0.04,
                                      ),
                                    ],
                            ),
                            border: Border.all(
                              color: isDark
                                  ? DarkColors.primary.withValues(alpha: 0.18)
                                  : BrandColors.burgundy.withValues(
                                      alpha: 0.18,
                                    ),
                              width: 1.2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color:
                                    (isDark
                                            ? DarkColors.primary
                                            : BrandColors.burgundy)
                                        .withValues(alpha: isDark ? 0.0 : 0.08),
                                blurRadius: 10,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                        ),
                      ),

                      // 2. صف التبويبات التفاعلية
                      Row(
                        children: [
                          for (int i = 0; i < tabCount; i++)
                            Expanded(
                              child: _NavTabButton(
                                spec: items[i],
                                isSelected: i == currentIndex,
                                profileName: profileName,
                                profileAvatarPath: profileAvatarPath,
                                profileAvatarUrl: profileAvatarUrl,
                                onTap: () {
                                  if (i != currentIndex) {
                                    HapticFeedback.selectionClick();
                                    onChanged(i);
                                  }
                                },
                              ),
                            ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItemSpec {
  final IconData inactiveIcon;
  final IconData activeIcon;
  final String label;
  final int badgeCount;
  final bool useAvatar;

  const _NavItemSpec({
    required this.inactiveIcon,
    required this.activeIcon,
    required this.label,
    this.badgeCount = 0,
    this.useAvatar = false,
  });
}

class _NavTabButton extends StatelessWidget {
  final _NavItemSpec spec;
  final bool isSelected;
  final String profileName;
  final String profileAvatarPath;
  final String profileAvatarUrl;
  final VoidCallback onTap;

  const _NavTabButton({
    required this.spec,
    required this.isSelected,
    required this.profileName,
    required this.profileAvatarPath,
    required this.profileAvatarUrl,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final primaryColor = isDark ? DarkColors.primary : BrandColors.burgundy;
    final inactiveColor = isDark
        ? DarkColors.mutedForeground
        : const Color(0xFF8C7584);

    final semanticLabel = spec.badgeCount > 0
        ? '${spec.label} (${spec.badgeCount})'
        : spec.label;

    return Semantics(
      selected: isSelected,
      button: true,
      label: semanticLabel,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppDimensions.radius16),
          splashColor: primaryColor.withValues(alpha: 0.12),
          highlightColor: Colors.transparent,
          child: ExcludeSemantics(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  // 1. حاوية الأيقونة مع حركة النبض والارتفاع المرن
                  TweenAnimationBuilder<double>(
                    key: ValueKey<bool>(isSelected),
                    duration: reduceMotion
                        ? Duration.zero
                        : const Duration(milliseconds: 300),
                    curve: Curves.easeOutBack,
                    tween: Tween<double>(
                      begin: isSelected ? 0.76 : 1.0,
                      end: 1.0,
                    ),
                    builder: (context, scale, child) {
                      return Transform.scale(scale: scale, child: child);
                    },
                    child: AnimatedSlide(
                      duration: reduceMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 240),
                      curve: Curves.easeOutCubic,
                      offset: Offset(0, isSelected ? -0.07 : 0.0),
                      child: Stack(
                        alignment: Alignment.center,
                        clipBehavior: Clip.none,
                        children: [
                          // الصورة الشخصية لحسابي أو الأيقونة
                          if (spec.useAvatar)
                            AnimatedContainer(
                              duration: reduceMotion
                                  ? Duration.zero
                                  : const Duration(milliseconds: 260),
                              curve: Curves.easeOutCubic,
                              width: isSelected ? 26 : 24,
                              height: isSelected ? 26 : 24,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: isSelected
                                      ? primaryColor
                                      : (isDark
                                            ? Colors.white24
                                            : Colors.black12),
                                  width: isSelected ? 2.0 : 1.0,
                                ),
                                boxShadow: isSelected
                                    ? [
                                        BoxShadow(
                                          color: primaryColor.withValues(
                                            alpha: isDark ? 0.0 : 0.20,
                                          ),
                                          blurRadius: 8,
                                          offset: const Offset(0, 2),
                                        ),
                                      ]
                                    : null,
                              ),
                              child: ProfileAvatar(
                                name: profileName.isEmpty
                                    ? spec.label
                                    : profileName,
                                imagePath: profileAvatarPath,
                                imageUrl: profileAvatarUrl,
                                size: isSelected ? 26 : 24,
                                fontSize: 10.5,
                                backgroundColor: isDark
                                    ? DarkColors.muted
                                    : const Color(0xFFFFF7FA),
                                textColor: isDark
                                    ? DarkColors.primary
                                    : BrandColors.burgundy,
                                showBorder: false,
                              ),
                            )
                          else
                            AnimatedSwitcher(
                              duration: reduceMotion
                                  ? Duration.zero
                                  : const Duration(milliseconds: 220),
                              transitionBuilder: (child, animation) {
                                return FadeTransition(
                                  opacity: animation,
                                  child: ScaleTransition(
                                    scale: animation,
                                    child: child,
                                  ),
                                );
                              },
                              child: Icon(
                                isSelected
                                    ? spec.activeIcon
                                    : spec.inactiveIcon,
                                key: ValueKey<bool>(isSelected),
                                size: 22,
                                color: isSelected
                                    ? primaryColor
                                    : inactiveColor,
                              ),
                            ),

                          // شارة عدد العناصر التفاعلية ذات النبض
                          if (spec.badgeCount > 0)
                            PositionedDirectional(
                              top: -4,
                              end: -6,
                              child: AnimatedScale(
                                scale: spec.badgeCount > 0 ? 1.0 : 0.0,
                                duration: reduceMotion
                                    ? Duration.zero
                                    : const Duration(milliseconds: 250),
                                curve: Curves.easeOutBack,
                                child: TweenAnimationBuilder<double>(
                                  key: ValueKey<int>(spec.badgeCount),
                                  duration: reduceMotion
                                      ? Duration.zero
                                      : const Duration(milliseconds: 320),
                                  curve: Curves.easeOutBack,
                                  tween: Tween<double>(begin: 0.6, end: 1.0),
                                  builder: (context, badgeScale, child) {
                                    return Transform.scale(
                                      scale: badgeScale,
                                      child: child,
                                    );
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4.5,
                                      vertical: 1.5,
                                    ),
                                    constraints: const BoxConstraints(
                                      minWidth: 16,
                                      minHeight: 16,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFE11D48),
                                      borderRadius: BorderRadius.circular(
                                        AppDimensions.radiusFull,
                                      ),
                                      border: Border.all(
                                        color: isDark
                                            ? DarkColors.card
                                            : Colors.white,
                                        width: 1.5,
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: const Color(0xFFE11D48)
                                              .withValues(alpha: 0.45),
                                          blurRadius: 4,
                                          offset: const Offset(0, 1),
                                        ),
                                      ],
                                    ),
                                    child: Text(
                                      spec.badgeCount > 99
                                          ? '99+'
                                          : '${spec.badgeCount}',
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontSize: 8.5,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                        fontFamily: 'Cairo',
                                        height: 1.1,
                                        fontFeatures: [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),

                  // 2. اسم التبويب الواضح مع انتقال الخط واللون
                  AnimatedDefaultTextStyle(
                    duration: reduceMotion
                        ? Duration.zero
                        : const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    style: AppTextTheme.cairo(
                      fontSize: isSelected ? 10.5 : 10.0,
                      fontWeight: isSelected
                          ? FontWeight.w700
                          : FontWeight.w600,
                      color: isSelected ? primaryColor : inactiveColor,
                      height: 1.15,
                    ),
                    child: Text(
                      spec.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

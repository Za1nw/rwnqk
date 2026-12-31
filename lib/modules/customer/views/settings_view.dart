import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/di/core_providers.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/routing/app_nav.dart';
import 'package:rwnaqk_frontend/core/services/firebase/firebase_providers.dart';
import 'package:rwnaqk_frontend/core/theme/app_text_theme.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/utils/app_notifier.dart';
import 'package:rwnaqk_frontend/core/widgets/dialogs/app_confirm_dialog.dart';
import 'package:rwnaqk_frontend/modules/catalog/providers/discovery_providers.dart';
import 'package:rwnaqk_frontend/modules/customer/providers/customer_profile_providers.dart';
import 'package:rwnaqk_frontend/modules/customer/widgets/settings/ecommerce_orders_hub.dart';
import 'package:rwnaqk_frontend/modules/customer/widgets/settings/language_selection_sheet.dart';
import 'package:rwnaqk_frontend/modules/customer/widgets/settings/settings_group_card.dart';
import 'package:rwnaqk_frontend/modules/customer/widgets/settings/settings_list_tile.dart';
import 'package:rwnaqk_frontend/modules/customer/widgets/settings/settings_user_header.dart';
import 'package:rwnaqk_frontend/modules/customer/widgets/settings/theme_mode_selection_sheet.dart';
import 'package:rwnaqk_frontend/modules/orders/providers/orders_providers.dart';
import 'package:rwnaqk_frontend/modules/support/controllers/support_contact_actions.dart';
import 'package:rwnaqk_frontend/routes/app_routes.dart';

Future<void> _openLegalUrl(String url) async {
  final launched = await launchUrl(
    Uri.parse(url),
    mode: LaunchMode.externalApplication,
  );
  if (!launched) {
    AppNotifier.error('تعذر فتح الرابط في المتصفح.');
  }
}

/// الشاشة الرئيسية لـ "حسابي والإعدادات" وفق أفضل معايير تجربة المستخدم للمتاجر العالمية
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.invalidate(notificationPermissionProvider);
    }
  }

  Future<void> _confirmLogout(BuildContext context, WidgetRef ref) async {
    final confirmed = await AppConfirmDialog.show(
      title: Tk.settingsLogout.tr,
      message: Tk.settingsLogoutSubtitle.tr,
      confirmLabel: Tk.settingsLogout.tr,
      icon: Icons.logout_rounded,
      isDestructive: true,
    );
    if (confirmed == true) {
      await ref.read(customerSettingsProvider.notifier).logout();
    }
  }

  @override
  Widget build(BuildContext context) {
    final access = ref.watch(accountViewAccessProvider);
    final isAuthenticated = access == AccountViewAccessState.authenticated;
    final isCheckingSession = access == AccountViewAccessState.checkingSession;
    final customer = isAuthenticated
        ? ref.watch(currentCustomerProvider)
        : null;
    final settings = ref.watch(customerSettingsProvider);
    final settingsNotifier = ref.read(customerSettingsProvider.notifier);
    final notificationPermission = ref.watch(notificationPermissionProvider);
    final currentTheme = ref.watch(appThemeModeProvider);
    final currentLocale = ref.watch(appLocaleProvider);
    final remoteConfig = ref.watch(remoteConfigProvider);
    final appVersion = ref.watch(appVersionStringProvider);

    final isDark = Theme.of(context).brightness == Brightness.dark;

    final firstName = customer?.firstName?.trim();
    final fullName = customer?.fullName?.trim();
    final phone = customer?.phone?.trim() ?? '';
    final String displayName = (firstName != null && firstName.isNotEmpty)
        ? firstName
        : ((fullName != null && fullName.isNotEmpty)
              ? fullName.split(RegExp(r'\s+')).first
              : '');

    String themeBadge;
    switch (currentTheme) {
      case ThemeMode.dark:
        themeBadge = 'داكن';
        break;
      case ThemeMode.light:
        themeBadge = 'فاتح';
        break;
      case ThemeMode.system:
        themeBadge = 'تلقائي';
        break;
    }

    final isArabic = currentLocale.languageCode == 'ar';

    return Scaffold(
      backgroundColor: context.background,
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final w = constraints.maxWidth;
            final hPadding = w >= 900 ? 28.0 : (w >= 520 ? 22.0 : 16.0);
            final isWide = w >= 820;

            final preferencesGroup = SettingsGroupCard(
              title: 'تفضيلات ومظهر التطبيق',
              icon: Icons.tune_rounded,
              children: [
                // الإشعارات العامة
                SettingsListTile(
                  icon: Icons.notifications_none_rounded,
                  title: 'الإشعارات العامة',
                  subtitle: 'إشعارات العروض الخاصة وحالة الشحنات',
                  showChevron: false,
                  trailing: notificationPermission.when(
                    data: (isEnabled) => _BrandNotificationSwitch(
                      value: isEnabled,
                      isDark: isDark,
                      onChanged: settings.isUpdatingNotifications
                          ? null
                          : settingsNotifier.updateNotificationsPermission,
                    ),
                    loading: () => _BrandNotificationSwitch(
                      value: false,
                      isDark: isDark,
                      onChanged: null,
                    ),
                    error: (error, stackTrace) => IconButton(
                      tooltip:
                          'تعذر التحقق من إذن الإشعارات. اضغط لإعادة المحاولة.',
                      onPressed: () =>
                          ref.invalidate(notificationPermissionProvider),
                      icon: const Icon(Icons.refresh_rounded),
                    ),
                  ),
                ),

                // مظهر التطبيق (ثيم)
                SettingsListTile(
                  icon: currentTheme == ThemeMode.dark
                      ? Icons.dark_mode_outlined
                      : (currentTheme == ThemeMode.light
                            ? Icons.light_mode_outlined
                            : Icons.brightness_auto_outlined),
                  title: Tk.settingsDarkMode.tr,
                  subtitle: currentTheme == ThemeMode.dark
                      ? 'الوضع الليلي (داكن)'
                      : (currentTheme == ThemeMode.light
                            ? 'الوضع النهاري (فاتح)'
                            : 'تلقائي (حسب الجهاز)'),
                  onTap: () => ThemeModeSelectionSheet.show(context),
                  trailing: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: (isDark ? BrandColors.gold : BrandColors.burgundy)
                          .withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color:
                            (isDark ? BrandColors.gold : BrandColors.burgundy)
                                .withValues(alpha: 0.30),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          themeBadge,
                          style: AppTextTheme.cairo(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: isDark
                                ? BrandColors.gold
                                : BrandColors.burgundy,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.chevron_left_rounded,
                          size: 16,
                          color: isDark
                              ? BrandColors.gold
                              : BrandColors.burgundy,
                        ),
                      ],
                    ),
                  ),
                ),

                // لغة التطبيق (مربوطة بمفتاح التحكم عن بُعد للإطلاق التدريجي)
                if (remoteConfig.featureLanguageSwitcherEnabled)
                  SettingsListTile(
                    icon: Icons.language_rounded,
                    title: Tk.settingsLanguage.tr,
                    subtitle: isArabic
                        ? 'العربية (اليمن)'
                        : 'English (International)',
                    onTap: () => LanguageSelectionSheet.show(context),
                    trailing: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color:
                            (isDark ? BrandColors.gold : BrandColors.burgundy)
                                .withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color:
                              (isDark ? BrandColors.gold : BrandColors.burgundy)
                                  .withValues(alpha: 0.30),
                          width: 1,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            isArabic ? 'العربية' : 'English',
                            style: AppTextTheme.cairo(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: isDark
                                  ? BrandColors.gold
                                  : BrandColors.burgundy,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            Icons.chevron_left_rounded,
                            size: 16,
                            color: isDark
                                ? BrandColors.gold
                                : BrandColors.burgundy,
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );

            final supportGroup = SettingsGroupCard(
              title: Tk.settingsSupport.tr,
              icon: Icons.support_agent_outlined,
              children: [
                SettingsListTile(
                  icon: Icons.headset_mic_outlined,
                  title: 'تواصل معنا',
                  subtitle: 'خدمة العملاء ومواقع التواصل الاجتماعي',
                  onTap: () =>
                      SupportContactActions.showContactOptions(context),
                ),
                if (remoteConfig.featureHelpCenterEnabled)
                  SettingsListTile(
                    icon: Icons.help_outline_rounded,
                    title: Tk.settingsHelpCenter.tr,
                    subtitle: Tk.settingsHelpCenterSubtitle.tr,
                    onTap: () => AppNav.toNamed(AppRoutes.helpCenter),
                  ),
                SettingsListTile(
                  icon: Icons.phone_outlined,
                  title: 'اتصال بخدمة العملاء',
                  subtitle: 'اتصل على ${remoteConfig.supportPhone}',
                  onTap: SupportContactActions.callCustomerService,
                ),
                if (kDebugMode)
                  SettingsListTile(
                    icon: Icons.auto_awesome_outlined,
                    title: 'معاينة شاشة الترحيب (Debug)',
                    subtitle: 'اختبار شاشة البداية دون حذف بيانات التطبيق',
                    onTap: () => AppNav.toNamed(AppRoutes.onboarding),
                  ),
              ],
            );

            final legalGroup = SettingsGroupCard(
              title: 'السياسات والخصوصية',
              icon: Icons.policy_outlined,
              children: [
                SettingsListTile(
                  icon: Icons.privacy_tip_outlined,
                  title: 'سياسة الخصوصية',
                  subtitle: 'اطلع على كيفية جمع وحماية بياناتك',
                  onTap: () => _openLegalUrl(remoteConfig.privacyPolicyUrl),
                ),
                SettingsListTile(
                  icon: Icons.description_outlined,
                  title: 'الشروط والأحكام',
                  subtitle: 'شروط استخدام تطبيق ومتجر رونقك',
                  onTap: () => _openLegalUrl(remoteConfig.termsUrl),
                ),
                if (isAuthenticated)
                  Consumer(
                    builder: (context, ref, _) {
                      final privacy = ref.watch(discoveryPrivacyProvider);
                      final isPersonalized = !privacy.isOptedOut;
                      return SwitchListTile.adaptive(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 4,
                        ),
                        secondary: Icon(
                          Icons.tune_rounded,
                          color: isDark
                              ? BrandColors.gold
                              : BrandColors.burgundy,
                        ),
                        title: const Text('تخصيص الاكتشاف والترتيب'),
                        subtitle: Text(
                          privacy.errorMessage ??
                              'إيقاف التخصيص يعرض الترتيب العام ويزيل اهتماماتك المحفوظة.',
                        ),
                        value: isPersonalized,
                        onChanged: privacy.isSaving
                            ? null
                            : (enable) async {
                                await ref
                                    .read(discoveryPrivacyProvider.notifier)
                                    .setOptOut(!enable);
                              },
                      );
                    },
                  ),
              ],
            );

            return SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              padding: EdgeInsets.fromLTRB(
                hPadding,
                12,
                hPadding,
                88 + MediaQuery.paddingOf(context).bottom,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1120),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 1. ترويسة المتجر الراقية لصفحة الحساب
                      Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    Tk.navAccount.tr, // 'حسابي'
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTextTheme.cairo(
                                      fontSize: 22,
                                      fontWeight: FontWeight.w900,
                                      color: context.foreground,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'أهلاً بك في عالم رَوْنَقُك الفاخر',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTextTheme.cairo(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: isDark
                                          ? AppColors.textSecondaryDark
                                          : AppColors.textSecondaryLight,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),

                            // زر التواصل عبر واتساب
                            _TopActionButton(
                              icon: Icons.chat_bubble_outline_rounded,
                              tooltip: 'تواصل مع خدمة العملاء عبر واتساب',
                              onTap: SupportContactActions.launchWhatsApp,
                            ),
                            if (remoteConfig.featureHelpCenterEnabled) ...[
                              const SizedBox(width: 8),

                              // زر مركز المساعدة
                              _TopActionButton(
                                icon: Icons.help_outline_rounded,
                                tooltip: Tk.settingsHelpCenter.tr,
                                onTap: () =>
                                    AppNav.toNamed(AppRoutes.helpCenter),
                              ),
                            ],
                          ],
                        ),
                      ),

                      // 2. بطاقة العضوية أو حالة التحقق أو الزائر
                      if (isCheckingSession)
                        const _CheckingSessionProfileHeader()
                      else if (isAuthenticated && customer != null)
                        SettingsUserHeader(
                          name: displayName,
                          phone: phone,
                          avatarPath: '',
                          avatarUrl: customer.avatarUrl ?? '',
                          isVerified: customer.phoneVerifiedAt != null,
                          onTap: () => AppNav.toNamed(AppRoutes.profile),
                          onEdit: () => AppNav.toNamed(AppRoutes.editProfile),
                        )
                      else if (isAuthenticated)
                        _OfflineProfileHeader(
                          onRetry: () => ref
                              .read(authSessionProvider.notifier)
                              .bootstrapSession(),
                        )
                      else
                        _GuestProfileHeader(
                          onLogin: () => AppNav.toNamed(AppRoutes.login),
                        ),

                      const SizedBox(height: 16),

                      if (isWide)
                        Row(
                          key: const ValueKey('settings_wide_layout'),
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 6,
                              child: Column(
                                children: [
                                  if (isAuthenticated) ...[
                                    const _AuthenticatedCommerceSections(),
                                    const SizedBox(height: 16),
                                  ],
                                  preferencesGroup,
                                ],
                              ),
                            ),
                            const SizedBox(width: 18),
                            Expanded(
                              flex: 5,
                              child: Column(
                                children: [
                                  if (isAuthenticated) ...[
                                    const _AuthenticatedSecuritySection(),
                                    const SizedBox(height: 16),
                                  ],
                                  supportGroup,
                                  const SizedBox(height: 16),
                                  legalGroup,
                                  if (isAuthenticated) ...[
                                    const SizedBox(height: 16),
                                    _AuthenticatedSessionSection(
                                      onLogout: () =>
                                          _confirmLogout(context, ref),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        )
                      else ...[
                        if (isAuthenticated) ...[
                          const _AuthenticatedCommerceSections(),
                          const SizedBox(height: 16),
                        ],
                        preferencesGroup,
                        if (isAuthenticated) ...[
                          const SizedBox(height: 16),
                          const _AuthenticatedSecuritySection(),
                        ],
                        const SizedBox(height: 16),
                        supportGroup,
                        const SizedBox(height: 16),
                        legalGroup,
                        if (isAuthenticated) ...[
                          const SizedBox(height: 16),
                          _AuthenticatedSessionSection(
                            onLogout: () => _confirmLogout(context, ref),
                          ),
                        ],
                      ],
                      const SizedBox(height: 14),

                      // 9. تذييل وهوية المتجر
                      Center(
                        child: Column(
                          children: [
                            Text(
                              'رَوْنَقُك • RWNQK',
                              style: AppTextTheme.cairo(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color:
                                    (isDark
                                            ? AppColors.gold
                                            : AppColors.burgundy)
                                        .withValues(alpha: 0.75),
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'الإصدار $appVersion',
                              style: AppTextTheme.cairo(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: isDark
                                    ? AppColors.textSecondaryDark.withValues(
                                        alpha: 0.6,
                                      )
                                    : AppColors.textSecondaryLight.withValues(
                                        alpha: 0.7,
                                      ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _BrandNotificationSwitch extends StatelessWidget {
  const _BrandNotificationSwitch({
    required this.value,
    required this.isDark,
    required this.onChanged,
  });

  final bool value;
  final bool isDark;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final inactiveTrack = isDark ? AppColors.burgundy900 : AppColors.burgundy50;
    final inactiveThumb = isDark
        ? AppColors.burgundy300
        : AppColors.burgundy500;

    return Switch(
      value: value,
      onChanged: onChanged,
      trackColor: WidgetStateProperty.resolveWith<Color?>((states) {
        if (states.contains(WidgetState.selected)) {
          return BrandColors.burgundy.withValues(
            alpha: states.contains(WidgetState.disabled) ? 0.75 : 1,
          );
        }
        return inactiveTrack;
      }),
      thumbColor: WidgetStateProperty.resolveWith<Color?>((states) {
        if (states.contains(WidgetState.selected)) return Colors.white;
        return inactiveThumb;
      }),
      trackOutlineColor: WidgetStateProperty.resolveWith<Color?>((states) {
        if (states.contains(WidgetState.selected)) {
          return BrandColors.burgundy;
        }
        return isDark ? AppColors.burgundy400 : AppColors.burgundy200;
      }),
      thumbIcon: WidgetStateProperty.resolveWith<Icon?>((states) {
        if (states.contains(WidgetState.selected)) {
          return const Icon(
            Icons.check_rounded,
            size: 14,
            color: BrandColors.burgundy,
          );
        }
        return null;
      }),
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
  }
}

class _TopActionButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  const _TopActionButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: context.card,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: context.border.withValues(alpha: isDark ? 0.35 : 0.45),
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.03),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Center(
            child: Icon(
              icon,
              size: 20,
              color: isDark ? AppColors.gold : AppColors.burgundy,
            ),
          ),
        ),
      ),
    );
  }
}

/// بطاقة تظهر عند تعذر الاتصال بالسيرفر لجلب بيانات الحساب
class _OfflineProfileHeader extends StatelessWidget {
  final VoidCallback onRetry;

  const _OfflineProfileHeader({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? [const Color(0xFF3B1525), const Color(0xFF260815)]
              : [const Color(0xFF5E102F), const Color(0xFF380017)],
        ),
        border: Border.all(
          color: BrandColors.gold.withValues(alpha: 0.35),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.15),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.10),
              border: Border.all(
                color: BrandColors.gold.withValues(alpha: 0.4),
                width: 1,
              ),
            ),
            child: const Center(
              child: Icon(
                Icons.cloud_off_rounded,
                color: BrandColors.gold,
                size: 24,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'تعذر الاتصال بالخادم',
                  style: AppTextTheme.cairo(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'لم نتمكن من جلب بيانات حسابك المسجل',
                  style: AppTextTheme.cairo(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.white.withValues(alpha: 0.8),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          InkWell(
            onTap: onRetry,
            borderRadius: BorderRadius.circular(10),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: BrandColors.gold,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.refresh_rounded,
                    size: 15,
                    color: Color(0xFF1E0A17),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'إعادة المحاولة',
                    style: AppTextTheme.cairo(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF1E0A17),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// بطاقة الزائر غير المسجل مع زر تسجيل الدخول
class _GuestProfileHeader extends StatelessWidget {
  final VoidCallback onLogin;

  const _GuestProfileHeader({required this.onLogin});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? [const Color(0xFF38081D), const Color(0xFF220310)]
              : [const Color(0xFF6B0733), const Color(0xFF45011F)],
        ),
        border: Border.all(
          color: BrandColors.gold.withValues(alpha: 0.35),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.30 : 0.12),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.10),
              border: Border.all(
                color: BrandColors.gold.withValues(alpha: 0.4),
                width: 1,
              ),
            ),
            child: const Center(
              child: Icon(
                Icons.person_outline_rounded,
                color: BrandColors.gold,
                size: 24,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'أهلاً بك عزيزي الزائر',
                  style: AppTextTheme.cairo(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'سجّل الدخول لتصفح ومتابعة طلباتك',
                  style: AppTextTheme.cairo(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.white.withValues(alpha: 0.8),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          InkWell(
            onTap: onLogin,
            borderRadius: BorderRadius.circular(10),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: BrandColors.gold,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                'تسجيل الدخول',
                style: AppTextTheme.cairo(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF1E0A17),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// بطاقة محايدة تظهر أثناء التحقق من الجلسة لمنع ظهور خيارات الحساب أو الزائر بشكل خاطف
class _CheckingSessionProfileHeader extends StatelessWidget {
  const _CheckingSessionProfileHeader();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        color: context.card,
        border: Border.all(
          color: context.border.withValues(alpha: isDark ? 0.35 : 0.45),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              color: isDark ? BrandColors.gold : BrandColors.burgundy,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'جاري التحقق من الجلسة...',
              style: AppTextTheme.cairo(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: isDark
                    ? AppColors.textSecondaryDark
                    : AppColors.textSecondaryLight,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// أقسام التجارة والحساب المخصصة للمستخدم المسجل والمؤكد فقط
class _AuthenticatedCommerceSections extends ConsumerWidget {
  const _AuthenticatedCommerceSections();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final allOrders = ref.watch(ordersProvider).orders;
    final ordersCount = allOrders.length;

    final pendingCount = allOrders
        .where(
          (o) =>
              o.status.toLowerCase().contains('pending') ||
              o.status.contains('انتظار'),
        )
        .length;
    final processingCount = allOrders
        .where(
          (o) =>
              o.status.toLowerCase().contains('process') ||
              o.status.contains('تجهيز'),
        )
        .length;
    final shippingCount = allOrders
        .where(
          (o) =>
              o.status.toLowerCase().contains('ship') ||
              o.status.contains('طريق'),
        )
        .length;
    final reviewCount = allOrders
        .where(
          (o) =>
              o.status.toLowerCase().contains('deliver') ||
              o.status.contains('تقييم'),
        )
        .length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        EcommerceOrdersHub(
          totalOrders: ordersCount,
          pendingCount: pendingCount,
          processingCount: processingCount,
          shippingCount: shippingCount,
          reviewCount: reviewCount,
          onAllOrders: () => AppNav.toNamed(AppRoutes.orders),
        ),
        const SizedBox(height: 16),
        SettingsGroupCard(
          title: 'تفضيلات التسوق والشحن',
          icon: Icons.shopping_bag_outlined,
          children: [
            SettingsListTile(
              icon: Icons.location_on_outlined,
              title: Tk.settingsAddresses.tr,
              subtitle: 'إدارة وتعديل عناوين التوصيل والاستلام',
              onTap: () => AppNav.toNamed(AppRoutes.addresses),
            ),
            SettingsListTile(
              icon: Icons.favorite_border_rounded,
              title: Tk.wishlistTitle.tr,
              subtitle: 'استعراض قائمة المنتجات المفضلة',
              onTap: () => AppNav.toNamed(AppRoutes.wishlist),
            ),
          ],
        ),
      ],
    );
  }
}

/// قسم الأمان وحماية الحساب المخصص للمستخدم المسجل فقط
class _AuthenticatedSecuritySection extends ConsumerWidget {
  const _AuthenticatedSecuritySection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final twoFactorState = ref.watch(twoFactorSettingsNotifierProvider);
    final is2FaEnabled = twoFactorState.isEnabled;
    final show2FaOption = ref.watch(
      remoteConfigProvider.select((c) => c.feature2faEnabled),
    );

    return SettingsGroupCard(
      title: 'الأمان وحماية الحساب',
      icon: Icons.shield_outlined,
      children: [
        SettingsListTile(
          icon: Icons.lock_outline_rounded,
          title: 'كلمة المرور والأمان',
          subtitle: 'تغيير كلمة المرور وإدارة الجلسات والأجهزة النشطة',
          onTap: () => AppNav.toNamed(AppRoutes.passwordAndSecurity),
        ),
        if (show2FaOption)
          SettingsListTile(
            icon: Icons.security_rounded,
            title: 'المصادقة الثنائية',
            subtitle: is2FaEnabled
                ? 'المصادقة الثنائية مفعلة بحسابك'
                : 'تأمين الحساب برمز التحقق وتطبيق المصادقة (2FA)',
            onTap: () => AppNav.toNamed(AppRoutes.twoFactorAndPasskeys),
            trailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color:
                    (is2FaEnabled ? const Color(0xFF10B981) : BrandColors.gold)
                        .withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color:
                      (is2FaEnabled
                              ? const Color(0xFF10B981)
                              : BrandColors.gold)
                          .withValues(alpha: 0.35),
                  width: 1,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    is2FaEnabled ? 'مفعلة' : 'إعداد',
                    style: AppTextTheme.cairo(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: is2FaEnabled
                          ? const Color(0xFF10B981)
                          : (isDark ? BrandColors.gold : BrandColors.burgundy),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    Icons.chevron_left_rounded,
                    size: 16,
                    color: is2FaEnabled
                        ? const Color(0xFF10B981)
                        : (isDark ? BrandColors.gold : BrandColors.burgundy),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// قسم إدارة الجلسة وتسجيل الخروج المخصص للمستخدم المسجل فقط
class _AuthenticatedSessionSection extends StatefulWidget {
  final VoidCallback onLogout;

  const _AuthenticatedSessionSection({required this.onLogout});

  @override
  State<_AuthenticatedSessionSection> createState() =>
      _AuthenticatedSessionSectionState();
}

class _AuthenticatedSessionSectionState
    extends State<_AuthenticatedSessionSection> {
  bool _showAdvanced = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsGroupCard(
          title: 'إدارة الجلسة',
          icon: Icons.security_outlined,
          children: [
            SettingsListTile(
              icon: Icons.logout_rounded,
              title: Tk.settingsLogout.tr,
              subtitle: Tk.settingsLogoutSubtitle.tr,
              isDestructive: true,
              showChevron: false,
              trailing: Icon(
                Icons.logout_rounded,
                color: isDark
                    ? const Color(0xFFFFB4AB)
                    : const Color(0xFFB42318),
                size: 20,
              ),
              onTap: widget.onLogout,
            ),
          ],
        ),
        const SizedBox(height: 12),
        InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => setState(() => _showAdvanced = !_showAdvanced),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
            child: Row(
              children: [
                Text(
                  'إعدادات متقدمة',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
                const Spacer(),
                Icon(
                  _showAdvanced
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  color: Theme.of(context).colorScheme.primary,
                  size: 24,
                ),
              ],
            ),
          ),
        ),
        AnimatedCrossFade(
          duration: const Duration(milliseconds: 200),
          crossFadeState: _showAdvanced
              ? CrossFadeState.showSecond
              : CrossFadeState.showFirst,
          firstChild: const SizedBox.shrink(),
          secondChild: Container(
            decoration: BoxDecoration(
              color: isDark
                  ? Theme.of(context).colorScheme.surfaceContainerHigh
                  : Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: Theme.of(context).dividerColor.withValues(alpha: 0.14),
              ),
            ),
            child: SettingsListTile(
              icon: Icons.delete_forever_outlined,
              title: 'حذف الحساب',
              subtitle: 'طلب حذف الحساب والبيانات الشخصية نهائياً',
              isDestructive: true,
              onTap: () => AppNav.toNamed(AppRoutes.accountDeletion),
            ),
          ),
        ),
      ],
    );
  }
}

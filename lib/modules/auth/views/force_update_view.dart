import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/constants/local_storage_keys.dart';
import 'package:rwnaqk_frontend/core/di/core_providers.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart'
    show sharedPreferencesInstanceProvider;
import 'package:rwnaqk_frontend/core/routing/app_nav.dart';
import 'package:rwnaqk_frontend/core/services/firebase/firebase_providers.dart';
import 'package:rwnaqk_frontend/core/theme/app_text_theme.dart';
import 'package:rwnaqk_frontend/core/utils/app_notifier.dart';
import 'package:rwnaqk_frontend/core/widgets/app_button.dart';
import 'package:rwnaqk_frontend/modules/auth/widgets/auth_blob_background.dart';
import 'package:rwnaqk_frontend/modules/auth/widgets/auth_centered_container.dart';
import 'package:rwnaqk_frontend/routes/app_routes.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

/// فتح رابط المتجر الرسمي للتحديث بأمان.
Future<void> launchAppStoreUpdateUrl(AppRemoteConfig config) async {
  final rawUrl = config.storeUrlForPlatform(defaultTargetPlatform).trim();
  final uri = Uri.tryParse(rawUrl);
  if (uri == null ||
      !(uri.scheme == 'https' || uri.scheme == 'http') ||
      uri.host.isEmpty) {
    AppNotifier.info(
      'يرجى فتح متجر التطبيقات على جهازك وتحديث تطبيق رَوْنَقُك لأحدث إصدار.',
      isKey: false,
    );
    return;
  }

  try {
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched) {
      AppNotifier.error(
        'تعذر فتح متجر التطبيقات تلقائياً. يرجى التحديث من المتجر مباشرة.',
        isKey: false,
      );
    }
  } catch (_) {
    AppNotifier.error('تعذر فتح رابط التحديث على هذا الجهاز.', isKey: false);
  }
}

/// شاشة التحديث الإجباري [ForceUpdateScreen] غير القابلة للتخطي.
///
/// تُحجب بها النسخ القديمة غير المتوافقة مع الخادم أو المحظورة أمنياً عبر `blocked_builds_csv`.
class ForceUpdateScreen extends ConsumerStatefulWidget {
  const ForceUpdateScreen({super.key});

  @override
  ConsumerState<ForceUpdateScreen> createState() => _ForceUpdateScreenState();
}

class _ForceUpdateScreenState extends ConsumerState<ForceUpdateScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animController;
  late final Animation<double> _fadeAnim;
  late final Animation<Offset> _slideAnim;
  bool _isChecking = false;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _fadeAnim = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOutCubic,
    );
    _slideAnim = Tween<Offset>(begin: const Offset(0, 0.08), end: Offset.zero)
        .animate(
          CurvedAnimation(parent: _animController, curve: Curves.easeOutCubic),
        );
    _animController.forward();
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  Future<void> _handleRecheck() async {
    if (_isChecking) return;
    HapticFeedback.lightImpact();
    setState(() => _isChecking = true);

    await ref.read(remoteConfigProvider.notifier).forceRefresh();
    if (!mounted) return;

    final config = ref.read(remoteConfigProvider);
    final status = ref.read(appUpdateStatusProvider);
    if (config.maintenanceModeEnabled) {
      setState(() => _isChecking = false);
      AppNav.offAllNamed(AppRoutes.maintenance);
      return;
    }

    if (status != AppUpdateStatus.forceUpdateRequired) {
      await ref.read(authSessionProvider.notifier).bootstrapSession();
      if (!mounted) return;
      setState(() => _isChecking = false);
      final session = ref.read(authSessionProvider);
      AppNav.offAllNamed(
        (session.isAuthenticated || session.isGuest)
            ? AppRoutes.main
            : AppRoutes.login,
      );
      return;
    }

    setState(() => _isChecking = false);
    AppNotifier.info(
      'هذا الإصدار يتطلب التحديث من المتجر للمتابعة.',
      isKey: false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final config = ref.watch(remoteConfigProvider);
    final currentVersion = ref.watch(appVersionStringProvider);

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: context.background,
        body: AuthBlobBackground(
          child: SafeArea(
            child: AuthCenteredContainer(
              maxWidth: 480,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: FadeTransition(
                opacity: _fadeAnim,
                child: SlideTransition(
                  position: _slideAnim,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _buildHeroIcon(isDark),
                      const SizedBox(height: 26),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: BrandColors.gold.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(99),
                          border: Border.all(
                            color: BrandColors.gold.withValues(alpha: 0.40),
                          ),
                        ),
                        child: Text(
                          'تحديث إلزامي • الإصدار الحالي $currentVersion',
                          style: AppTextTheme.cairo(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: isDark
                                ? BrandColors.gold
                                : BrandColors.burgundy,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        config.updateTitleAr,
                        textAlign: TextAlign.center,
                        style: AppTextTheme.cairo(
                          fontSize: 23,
                          fontWeight: FontWeight.w900,
                          color: context.foreground,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        config.updateBodyAr,
                        textAlign: TextAlign.center,
                        style: AppTextTheme.cairo(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: context.mutedForeground,
                          height: 1.65,
                        ),
                      ),
                      const SizedBox(height: 32),
                      AppButton(
                        text: 'تحديث التطبيق الآن',
                        icon: Icons.system_update_rounded,
                        onPressed: () => launchAppStoreUpdateUrl(config),
                      ),
                      const SizedBox(height: 12),
                      TextButton.icon(
                        onPressed: _isChecking ? null : _handleRecheck,
                        icon: const Icon(Icons.refresh_rounded, size: 17),
                        label: Text(
                          _isChecking ? 'جاري التحقق...' : 'تحقق مجدداً',
                          style: AppTextTheme.cairo(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        style: TextButton.styleFrom(
                          foregroundColor: context.mutedForeground,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeroIcon(bool isDark) {
    return Container(
      width: 100,
      height: 100,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? [const Color(0xFF4A1028), const Color(0xFF280614)]
              : [const Color(0xFF6B0B36), const Color(0xFF3F041F)],
        ),
        border: Border.all(
          color: BrandColors.gold.withValues(alpha: isDark ? 0.55 : 0.45),
          width: 2.0,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF6B0B36)
                .withValues(alpha: isDark ? 0.40 : 0.25),
            blurRadius: 30,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: const Center(
        child: Icon(
          Icons.rocket_launch_rounded,
          size: 44,
          color: BrandColors.gold,
        ),
      ),
    );
  }
}

/// نافذة التحديث الاختياري القابلة للتخطي [SoftUpdateSheet] مع احترام مهلة التذكير.
class SoftUpdateSheet extends StatelessWidget {
  const SoftUpdateSheet({super.key, required this.config});

  final AppRemoteConfig config;
  static bool _isShowing = false;

  /// فحص الأهلية الزمنية وعرض النافذة السفلية بعد استقرار الواجهة إن توفر تحديث اختياري.
  static Future<void> maybeShow(ProviderContainer container) async {
    if (_isShowing) return;
    final navContext = appNavigatorKey.currentContext;
    if (navContext == null || !navContext.mounted) return;

    final config = container.read(remoteConfigProvider);
    final status = container.read(appUpdateStatusProvider);
    if (config.maintenanceModeEnabled ||
        status != AppUpdateStatus.softUpdateAvailable) {
      return;
    }

    final prefs =
        container.read(sharedPreferencesInstanceProvider) ??
        await SharedPreferences.getInstance();
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final lastMs = prefs.getInt(LocalStorageKeys.softUpdateLastPromptMs);
    final lastBuild = prefs.getInt(LocalStorageKeys.softUpdateLastPromptBuild);
    final cooldownMs = Duration(hours: config.softUpdateCooldownHours)
        .inMilliseconds;

    if (lastMs != null &&
        lastBuild == config.latestRecommendedBuild &&
        (nowMs - lastMs) < cooldownMs) {
      return;
    }

    await prefs.setInt(LocalStorageKeys.softUpdateLastPromptMs, nowMs);
    await prefs.setInt(
      LocalStorageKeys.softUpdateLastPromptBuild,
      config.latestRecommendedBuild,
    );

    if (!navContext.mounted) return;
    _isShowing = true;
    try {
      await showModalBottomSheet<void>(
        context: navContext,
        useSafeArea: true,
        backgroundColor: Colors.transparent,
        builder: (_) => SoftUpdateSheet(config: config),
      );
    } finally {
      _isShowing = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(22, 14, 22, 24),
      decoration: BoxDecoration(
        color: context.card,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        border: Border.all(
          color: isDark
              ? BrandColors.gold.withValues(alpha: 0.30)
              : context.border,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: context.border,
              borderRadius: BorderRadius.circular(99),
            ),
          ),
          const SizedBox(height: 18),
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: context.primary.withValues(alpha: 0.10),
              border: Border.all(
                color: BrandColors.gold.withValues(alpha: 0.45),
              ),
            ),
            child: Icon(
              Icons.system_update_alt_rounded,
              color: isDark ? BrandColors.gold : BrandColors.burgundy,
              size: 28,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            config.updateTitleAr,
            textAlign: TextAlign.center,
            style: AppTextTheme.cairo(
              fontSize: 18,
              fontWeight: FontWeight.w900,
              color: context.foreground,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            config.updateBodyAr,
            textAlign: TextAlign.center,
            style: AppTextTheme.cairo(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: context.mutedForeground,
              height: 1.55,
            ),
          ),
          const SizedBox(height: 22),
          AppButton(
            text: 'تحديث الآن',
            icon: Icons.open_in_new_rounded,
            onPressed: () {
              Navigator.of(context).pop();
              launchAppStoreUpdateUrl(config);
            },
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(
              'لاحقاً، متابعة التسوق',
              style: AppTextTheme.cairo(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: context.mutedForeground,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

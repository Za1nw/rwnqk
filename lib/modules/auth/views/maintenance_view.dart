import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/di/core_providers.dart';
import 'package:rwnaqk_frontend/core/routing/app_nav.dart';
import 'package:rwnaqk_frontend/core/services/firebase/firebase_providers.dart';
import 'package:rwnaqk_frontend/core/theme/app_text_theme.dart';
import 'package:rwnaqk_frontend/core/utils/app_notifier.dart';
import 'package:rwnaqk_frontend/core/widgets/app_button.dart';
import 'package:rwnaqk_frontend/modules/auth/widgets/auth_blob_background.dart';
import 'package:rwnaqk_frontend/modules/auth/widgets/auth_centered_container.dart';
import 'package:rwnaqk_frontend/modules/support/controllers/support_contact_actions.dart';
import 'package:rwnaqk_frontend/routes/app_routes.dart';

/// شاشة وضع الصيانة الملكية الفاخرة [MaintenanceScreen].
///
/// تُفعّل عن بُعد عبر Firebase Remote Config لحماية الخادم أثناء الترقيات المجدولة
/// وتوفر للعميل توضيحاً راقياً، موعد العودة المتوقع (إن وُجد)، وزر تواصل مباشر مع الدعم.
class MaintenanceScreen extends ConsumerStatefulWidget {
  const MaintenanceScreen({super.key});

  @override
  ConsumerState<MaintenanceScreen> createState() => _MaintenanceScreenState();
}

class _MaintenanceScreenState extends ConsumerState<MaintenanceScreen>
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

  String? _formatEta(String rawIso) {
    final trimmed = rawIso.trim();
    if (trimmed.isEmpty) return null;
    final parsed = DateTime.tryParse(trimmed)?.toLocal();
    if (parsed == null) return trimmed;
    final hour12 = parsed.hour % 12 == 0 ? 12 : parsed.hour % 12;
    final period = parsed.hour >= 12 ? 'م' : 'ص';
    final min = parsed.minute.toString().padLeft(2, '0');
    final day = parsed.day.toString().padLeft(2, '0');
    final month = parsed.month.toString().padLeft(2, '0');
    return '$day/$month/${parsed.year} • $hour12:$min $period';
  }

  Future<void> _handleCheckAgain() async {
    if (_isChecking) return;
    HapticFeedback.lightImpact();
    setState(() => _isChecking = true);

    await ref.read(remoteConfigProvider.notifier).forceRefresh();
    if (!mounted) return;

    final config = ref.read(remoteConfigProvider);
    final updateStatus = ref.read(appUpdateStatusProvider);

    if (!config.maintenanceModeEnabled) {
      if (updateStatus == AppUpdateStatus.forceUpdateRequired) {
        setState(() => _isChecking = false);
        AppNav.offAllNamed(AppRoutes.forceUpdate);
        return;
      }

      // استعادة الجلسة بعد انتهاء الصيانة قبل فتح المتجر
      await ref.read(authSessionProvider.notifier).bootstrapSession();
      if (!mounted) return;
      setState(() => _isChecking = false);

      final session = ref.read(authSessionProvider);
      final target = (session.isAuthenticated || session.isGuest)
          ? AppRoutes.main
          : AppRoutes.login;
      AppNotifier.success('انتهت أعمال الصيانة، أهلاً بك مجدداً في رَوْنَقُك.');
      AppNav.offAllNamed(target);
      return;
    }

    setState(() => _isChecking = false);
    AppNotifier.info(
      'لا تزال أعمال التحسين والصيانة جارية، سنعود لخدمتكم قريباً.',
      isKey: false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final config = ref.watch(remoteConfigProvider);
    final etaText = _formatEta(config.maintenanceEtaIso);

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
                      Text(
                        config.maintenanceTitleAr,
                        textAlign: TextAlign.center,
                        style: AppTextTheme.cairo(
                          fontSize: 23,
                          fontWeight: FontWeight.w900,
                          color: context.foreground,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        config.maintenanceMessageAr,
                        textAlign: TextAlign.center,
                        style: AppTextTheme.cairo(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: context.mutedForeground,
                          height: 1.65,
                        ),
                      ),
                      if (etaText != null) ...[
                        const SizedBox(height: 18),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            color: context.card,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: BrandColors.gold.withValues(alpha: 0.40),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.schedule_rounded,
                                size: 17,
                                color: BrandColors.gold,
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  'العودة المتوقعة: $etaText',
                                  style: AppTextTheme.cairo(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: context.foreground,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 32),
                      AppButton(
                        text: 'تحقق من انتهاء الصيانة',
                        icon: Icons.refresh_rounded,
                        isLoading: _isChecking,
                        onPressed: _handleCheckAgain,
                      ),
                      if (config.maintenanceWhatsappEnabled) ...[
                        const SizedBox(height: 14),
                        TextButton.icon(
                          onPressed: _isChecking
                              ? null
                              : SupportContactActions.launchWhatsApp,
                          icon: const Icon(
                            Icons.support_agent_rounded,
                            size: 18,
                          ),
                          label: Text(
                            'تواصل مع خدمة العملاء عبر واتساب',
                            style: AppTextTheme.cairo(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          style: TextButton.styleFrom(
                            foregroundColor: isDark
                                ? BrandColors.gold
                                : BrandColors.burgundy,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 10,
                            ),
                          ),
                        ),
                      ],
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
          Icons.build_rounded,
          size: 44,
          color: BrandColors.gold,
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/services/firebase/firebase_providers.dart';
import 'package:rwnaqk_frontend/core/theme/app_text_theme.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/utils/app_validators.dart';
import 'package:rwnaqk_frontend/core/widgets/app_button.dart';
import 'package:rwnaqk_frontend/core/widgets/app_input_field.dart';
import 'package:rwnaqk_frontend/core/widgets/app_password_field.dart';
import 'package:rwnaqk_frontend/modules/auth/providers/auth_flow_providers.dart';
import 'package:rwnaqk_frontend/modules/auth/widgets/auth_blob_background.dart';
import 'package:rwnaqk_frontend/modules/auth/widgets/auth_form_page_layout.dart';

/// شاشة تسجيل الدخول بتصميم ملكي فاخر، هرمية واضحة، وانسيابية حركية تامة
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen>
    with SingleTickerProviderStateMixin {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final AnimationController _animController;
  late final Animation<double> _fadeAnim;
  late final Animation<Offset> _slideAnim;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );
    _fadeAnim = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOutCubic,
    );
    _slideAnim = Tween<Offset>(begin: const Offset(0, 0.04), end: Offset.zero)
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

  BoxDecoration _podDecoration(BuildContext context, bool isDark) {
    return BoxDecoration(
      color: context.card,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: context.border, width: 1.0),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(loginFormProvider);
    final notifier = ref.read(loginFormProvider.notifier);
    final isDark = context.isDark;
    final authFlags = ref.watch(
      remoteConfigProvider.select(
        (c) => (
          guestEnabled: c.featureGuestModeEnabled,
          registrationEnabled: c.featureRegistrationEnabled,
        ),
      ),
    );

    return Scaffold(
      backgroundColor: context.background,
      body: AuthBlobBackground(
        child: SafeArea(
          child: AuthFormPageLayout(
            child: FadeTransition(
              opacity: _fadeAnim,
              child: SlideTransition(
                position: _slideAnim,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 28),

                    // 1. أيقونة تسجيل الدخول
                    Center(
                      child: Container(
                        width: 62,
                        height: 62,
                        decoration: BoxDecoration(
                          color: context.card,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: context.border, width: 1.0),
                        ),
                        child: Center(
                          child: Icon(
                            Icons.lock_open_rounded,
                            size: 28,
                            color: context.primary,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // 2. كبسولة الأمان
                    Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: context.muted,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: context.border, width: 1),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.shield_outlined,
                              size: 13,
                              color: context.primary,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              'تسجيل الدخول الآمن',
                              style: AppTextTheme.cairo(
                                color: context.foreground,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // 3. العنوان الرئيسي والوصف الإرشادي
                    Text(
                      Tk.loginTitle.tr,
                      textAlign: TextAlign.center,
                      style: AppTextTheme.cairo(
                        fontSize: 27,
                        fontWeight: FontWeight.w900,
                        color: context.foreground,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'سجّل دخولك للمتابعة والوصول إلى حقيبتك ومفضلاتك',
                      textAlign: TextAlign.center,
                      style: AppTextTheme.cairo(
                        fontSize: 13.5,
                        color: context.mutedForeground,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 24),

                    // 4. بطاقة بيانات تسجيل الدخول
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: _podDecoration(context, isDark),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _buildPodHeader(
                              context,
                              icon: Icons.fingerprint_rounded,
                              title: 'بيانات الحساب',
                              subtitle:
                                  'أدخل رقم هاتفك اليمني وكلمة المرور للمتابعة',
                              isDark: isDark,
                            ),
                            const SizedBox(height: 18),

                            // رقم الهاتف اليمني
                            AppInputField(
                              controller: notifier.phoneController,
                              label: Tk.registerPhoneLabel.tr,
                              hint: '77xxxxxxx',
                              prefixIcon: Icons.phone_android_rounded,
                              prefixText: '+967 ',
                              keyboardType: TextInputType.phone,
                              textInputAction: TextInputAction.next,
                              validator: AppValidators.yemenPhone,
                            ),
                            const SizedBox(height: 14),

                            // كلمة المرور
                            AppPasswordField(
                              controller: notifier.passwordController,
                              label: Tk.loginPasswordLabel.tr,
                              hint: Tk.loginPasswordHint.tr,
                              prefixIcon: Icons.lock_outline_rounded,
                              textInputAction: TextInputAction.done,
                              validator: AppValidators.password,
                            ),
                            const SizedBox(height: 6),

                            // رابط نسيت كلمة المرور
                            Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: TextButton(
                                onPressed: notifier.goToForgotPassword,
                                style: TextButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                    vertical: 4,
                                  ),
                                  splashFactory: NoSplash.splashFactory,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.help_outline_rounded,
                                      size: 13,
                                      color: context.primary,
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      Tk.loginForgot.tr,
                                      style: AppTextTheme.cairo(
                                        color: context.primary,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 12.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),

                            // زر تسجيل الدخول الرئيسي
                            AppButton(
                              text: Tk.loginSignIn.tr,
                              icon: Icons.arrow_forward_rounded,
                              isLoading: state.isLoading,
                              height: 52,
                              borderRadius: 16,
                              onPressed: state.isLoading
                                  ? null
                                  : () => notifier.login(key: _formKey),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 22),

                    // 5. كرت الدخول كزائر (وضع الاستكشاف الراقي)
                    if (authFlags.guestEnabled) ...[
                      _buildGuestExploreCard(context, isDark, notifier),
                      const SizedBox(height: 22),
                    ],

                    // 6. قسم إنشاء حساب جديد (الفوتر)
                    if (authFlags.registrationEnabled)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            Tk.loginNoAccount.tr,
                            style: AppTextTheme.cairo(
                              color: context.mutedForeground,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(width: 6),
                          InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: notifier.goToRegister,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 4,
                              ),
                              child: Text(
                                Tk.loginCreateAccount.tr,
                                style:
                                    AppTextTheme.cairo(
                                      color: context.primary,
                                      fontWeight: FontWeight.w900,
                                      fontSize: 13.5,
                                    ).copyWith(
                                      decoration: TextDecoration.underline,
                                      decorationColor: context.primary,
                                    ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    const SizedBox(height: 28),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// رأس البطاقة المعيارية (Pod Header)
  Widget _buildPodHeader(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    bool isDark = false,
  }) {
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: context.muted,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: context.border, width: 1),
          ),
          child: Icon(icon, size: 18, color: context.primary),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: AppTextTheme.cairo(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: context.foreground,
                ),
              ),
              Text(
                subtitle,
                style: AppTextTheme.cairo(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  color: context.mutedForeground,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// كرت استكشاف المتجر كزائر (بدون تسجيل دخول)
  Widget _buildGuestExploreCard(
    BuildContext context,
    bool isDark,
    LoginFormNotifier notifier,
  ) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          HapticFeedback.lightImpact();
          notifier.continueAsGuest();
        },
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: context.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: context.border, width: 1.0),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: context.muted,
                ),
                child: Icon(
                  Icons.explore_outlined,
                  size: 18,
                  color: context.primary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'تصفح المتجر كزائر',
                      style: AppTextTheme.cairo(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: context.foreground,
                      ),
                    ),
                    Text(
                      'استكشف التشكيلات والمنتجات بدون تسجيل دخول',
                      style: AppTextTheme.cairo(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: context.mutedForeground,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_ios_rounded,
                size: 13,
                color: context.primary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

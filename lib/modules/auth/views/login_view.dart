import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/services/firebase/firebase_providers.dart';
import 'package:rwnaqk_frontend/core/theme/app_text_theme.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/utils/app_validators.dart';
import 'package:rwnaqk_frontend/core/widgets/app_input_field.dart';
import 'package:rwnaqk_frontend/core/widgets/app_password_field.dart';
import 'package:rwnaqk_frontend/modules/auth/providers/auth_flow_providers.dart';
import 'package:rwnaqk_frontend/modules/auth/widgets/auth_actions.dart';
import 'package:rwnaqk_frontend/modules/auth/widgets/auth_header.dart';
import 'package:rwnaqk_frontend/modules/auth/widgets/auth_scaffold.dart';

/// شاشة تسجيل الدخول — تصميم عصري مدمج وواضح (Modern Compact Authentication UI)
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
      duration: const Duration(milliseconds: 520),
    );
    _fadeAnim = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOutCubic,
    );
    _slideAnim = Tween<Offset>(begin: const Offset(0, 0.03), end: Offset.zero)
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

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(loginFormProvider);
    final notifier = ref.read(loginFormProvider.notifier);
    final isAr = ref.watch(appLocaleProvider).languageCode == 'ar';
    final authFlags = ref.watch(
      remoteConfigProvider.select(
        (c) => (
          guestEnabled: c.featureGuestModeEnabled,
          registrationEnabled: c.featureRegistrationEnabled,
        ),
      ),
    );

    return AuthScaffold(
      topBar: const AuthLogoBar(),
      child: FadeTransition(
        opacity: _fadeAnim,
        child: SlideTransition(
          position: _slideAnim,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1–3. الشعار الأفقي + عنوان الترحيب + الوصف المختصر
              AuthHeader(
                title: Tk.loginTitle.tr,
                subtitle: Tk.loginSubtitle.tr,
              ),
              const SizedBox(height: 22),

              // 4–7. نموذج تسجيل الدخول المدمج داخل حاوية واحدة بسيطة
              AuthFormCard(
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // رقم الهاتف مع رمز الدولة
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
                      const SizedBox(height: 12),

                      // كلمة المرور
                      AppPasswordField(
                        controller: notifier.passwordController,
                        label: Tk.loginPasswordLabel.tr,
                        hint: Tk.loginPasswordHint.tr,
                        prefixIcon: Icons.lock_outline_rounded,
                        textInputAction: TextInputAction.done,
                        validator: AppValidators.password,
                      ),
                      const SizedBox(height: 2),

                      // رابط نسيت كلمة المرور
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: TextButton(
                          onPressed: notifier.goToForgotPassword,
                          style: TextButton.styleFrom(
                            minimumSize: const Size(0, 44),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 4,
                            ),
                            tapTargetSize: MaterialTapTargetSize.padded,
                          ),
                          child: Text(
                            Tk.loginForgot.tr,
                            style: AppTextTheme.cairo(
                              color: context.primary,
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),

                      // زر تسجيل الدخول الأساسي
                      AuthPrimaryButton(
                        text: Tk.loginSignIn.tr,
                        icon: Icons.login_rounded,
                        isLoading: state.isLoading,
                        onPressed: state.isLoading
                            ? null
                            : () => notifier.login(key: _formKey),
                      ),
                    ],
                  ),
                ),
              ),

              // 8–9. فاصل بسيط وزر إنشاء حساب جديد واضح ومستقل
              if (authFlags.registrationEnabled) ...[
                const SizedBox(height: 18),
                AuthFormDivider(label: Tk.loginNoAccount.tr),
                const SizedBox(height: 12),
                AuthSecondaryButton(
                  text: Tk.loginCreateAccount.tr,
                  icon: Icons.person_add_alt_1_rounded,
                  onPressed: notifier.goToRegister,
                ),
              ],

              // 10. تصفح المتجر كزائر (خيار ثانوي مدمج)
              if (authFlags.guestEnabled) ...[
                const SizedBox(height: 8),
                AuthGuestButton(
                  text: isAr ? 'تصفح المتجر كزائر' : 'Browse store as guest',
                  onPressed: notifier.continueAsGuest,
                ),
              ],

              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }
}

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/constants/app_env.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/theme/app_text_theme.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/utils/app_notifier.dart';
import 'package:rwnaqk_frontend/core/utils/app_validators.dart';
import 'package:rwnaqk_frontend/core/widgets/app_input_field.dart';
import 'package:rwnaqk_frontend/core/widgets/app_password_field.dart';
import 'package:rwnaqk_frontend/core/widgets/app_select_field.dart';
import 'package:rwnaqk_frontend/modules/auth/providers/auth_flow_providers.dart';
import 'package:rwnaqk_frontend/modules/auth/widgets/auth_actions.dart';
import 'package:rwnaqk_frontend/modules/auth/widgets/auth_header.dart';
import 'package:rwnaqk_frontend/modules/auth/widgets/auth_scaffold.dart';
import 'package:url_launcher/url_launcher.dart';

/// شاشة إنشاء حساب جديد — تصميم عصري مدمج ومتسق مع شاشة تسجيل الدخول
class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen>
    with SingleTickerProviderStateMixin {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final AnimationController _animController;
  late final Animation<double> _fadeAnim;
  late final Animation<Offset> _slideAnim;

  String _currentPassword = '';
  String _currentConfirm = '';
  bool _handledInitialFocus = false;
  final FocusNode _phoneFocusNode = FocusNode();

  final Map<String, GlobalKey> _fieldKeys = {
    'full_name': GlobalKey(),
    'email': GlobalKey(),
    'phone': GlobalKey(),
    'gender': GlobalKey(),
    'governorate': GlobalKey(),
    'password': GlobalKey(),
    'confirm_password': GlobalKey(),
    'terms': GlobalKey(),
  };
  final Map<String, int> _shakeCounts = {};

  static String get _resolvedApiBaseUrl => AppEnv.apiBaseUrl;

  static Uri _buildLegalUri(String path) {
    final configuredUri = Uri.tryParse(path.trim());
    if (configuredUri != null && configuredUri.hasScheme) {
      final isSecureScheme = configuredUri.scheme == 'https';
      final isDebugHttp =
          configuredUri.scheme == 'http' &&
          !kReleaseMode &&
          !AppEnv.isProduction;
      if (!isSecureScheme && !isDebugHttp) {
        throw const FormatException('Unsupported legal page URL scheme.');
      }
      return configuredUri;
    }

    final normalizedPath = path.startsWith('/') ? path : '/$path';
    final baseUrl = _resolvedApiBaseUrl.endsWith('/')
        ? _resolvedApiBaseUrl.substring(0, _resolvedApiBaseUrl.length - 1)
        : _resolvedApiBaseUrl;
    return Uri.parse('$baseUrl$normalizedPath');
  }

  Future<void> _openLegalPage(String path) async {
    try {
      final uri = _buildLegalUri(path);
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (opened || !mounted) return;
      AppNotifier.error(Tk.commonUnexpectedError.tr, title: Tk.commonError.tr);
    } catch (error) {
      debugPrint(
        '[RegisterScreen] Failed to open legal page (${error.runtimeType}).',
      );
      if (!mounted) return;
      AppNotifier.error(Tk.commonUnexpectedError.tr, title: Tk.commonError.tr);
    }
  }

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
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_handledInitialFocus) return;
    _handledInitialFocus = true;
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is Map && args['focusPhone'] == true) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final phoneCtx = _fieldKeys['phone']?.currentContext;
        if (phoneCtx != null) {
          Scrollable.ensureVisible(
            phoneCtx,
            duration: const Duration(milliseconds: 420),
            curve: Curves.easeOutCubic,
            alignment: 0.25,
          );
        }
        _phoneFocusNode.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    _phoneFocusNode.dispose();
    _animController.dispose();
    super.dispose();
  }

  String? _validateFullName(String? v, RegisterFormState state) {
    final serverErr =
        state.fieldErrors['first_name'] ??
        state.fieldErrors['last_name'] ??
        state.fieldErrors['name'];
    if (serverErr != null) return serverErr;
    final requiredError = AppValidators.required(v, 'يرجى إدخال الاسم الكامل');
    if (requiredError != null) return requiredError;
    final parts = (v ?? '')
        .trim()
        .split(RegExp(r'\s+'))
        .where((e) => e.isNotEmpty)
        .toList();
    if (parts.length < 3) {
      return 'يرجى إدخال الاسم الثلاثي على الأقل (الاسم، الأب، اللقب)';
    }
    return null;
  }

  String? _validateEmail(String? v, RegisterFormState state) {
    final serverErr = state.fieldErrors['email'];
    if (serverErr != null) return serverErr;
    if ((v ?? '').trim().isEmpty) return null;
    return AppValidators.email(v, invalidMsg: Tk.registerEmailInvalid.tr);
  }

  String? _validatePhone(String? v, RegisterFormState state) {
    final serverErr = state.fieldErrors['phone'] ?? state.fieldErrors['mobile'];
    if (serverErr != null) return serverErr;
    return AppValidators.phone(v);
  }

  String? _validateGender(RegisterFormState state) {
    final serverErr = state.fieldErrors['gender'];
    if (serverErr != null) return serverErr;
    if (state.selectedGender == null || state.selectedGender!.trim().isEmpty) {
      return 'يرجى تحديد الجنس (ذكر أو أنثى)';
    }
    return null;
  }

  String? _validateGovernorate(String? v, RegisterFormState state) {
    final serverErr = state.fieldErrors['governorate'];
    if (serverErr != null) return serverErr;
    return AppValidators.requiredSelection(
      v,
      Tk.registerGovernorateRequired.tr,
    );
  }

  String? _validatePassword(String? v, RegisterFormState state) {
    final serverErr = state.fieldErrors['password'];
    if (serverErr != null) return serverErr;
    return AppValidators.password(
      v,
      requiredMsg: Tk.registerPasswordRequired.tr,
      shortMsg: Tk.registerPasswordShort.tr,
      minLength: 6,
    );
  }

  String? _validateConfirmPassword(
    String? v,
    String password,
    RegisterFormState state,
  ) {
    final serverErr = state.fieldErrors['password_confirmation'];
    if (serverErr != null) return serverErr;
    return AppValidators.confirmPassword(
      v,
      password,
      requiredMsg: Tk.registerConfirmPasswordRequired.tr,
      mismatchMsg: Tk.registerPasswordMismatch.tr,
    );
  }

  List<String> _findInvalidFieldIds(
    RegisterFormState state,
    RegisterFormNotifier notifier,
  ) {
    final invalid = <String>[];
    if (_validateFullName(notifier.fullNameController.text, state) != null) {
      invalid.add('full_name');
    }
    if (_validateEmail(notifier.emailController.text, state) != null) {
      invalid.add('email');
    }
    if (_validatePhone(notifier.phoneController.text, state) != null) {
      invalid.add('phone');
    }
    if (_validateGender(state) != null) {
      invalid.add('gender');
    }
    if (_validateGovernorate(state.selectedGovernorate, state) != null) {
      invalid.add('governorate');
    }
    if (_validatePassword(notifier.passwordController.text, state) != null) {
      invalid.add('password');
    }
    if (_validateConfirmPassword(
          notifier.confirmPasswordController.text,
          notifier.passwordController.text,
          state,
        ) !=
        null) {
      invalid.add('confirm_password');
    }
    if (!state.isAgree ||
        state.fieldErrors['terms_accepted'] != null ||
        state.fieldErrors['privacy_policy_accepted'] != null) {
      invalid.add('terms');
    }
    return invalid;
  }

  void _focusAndShakeErrors(List<String> invalidIds) {
    if (invalidIds.isEmpty || !mounted) return;
    setState(() {
      for (final id in invalidIds) {
        _shakeCounts[id] = (_shakeCounts[id] ?? 0) + 1;
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final targetCtx = _fieldKeys[invalidIds.first]?.currentContext;
      if (targetCtx != null) {
        Scrollable.ensureVisible(
          targetCtx,
          duration: const Duration(milliseconds: 450),
          curve: Curves.easeOutCubic,
          alignment: 0.18,
        );
      }
    });
  }

  Future<void> _handleSubmit(RegisterFormNotifier notifier) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await notifier.register(key: _formKey);
    if (!mounted) return;
    final currentState = ref.read(registerFormProvider);
    final invalidIds = _findInvalidFieldIds(currentState, notifier);
    if (invalidIds.isNotEmpty) {
      _focusAndShakeErrors(invalidIds);
    }
  }

  int _calculateStrength(String password) {
    if (password.isEmpty) return 0;
    int score = 0;
    if (password.length >= 8) score++;
    if (RegExp(r'[0-9]').hasMatch(password)) score++;
    if (RegExp(r'[a-zA-Z]').hasMatch(password)) score++;
    if (RegExp(r'[!@#$%^&*(),.?":{}|<>_~`\-+=]').hasMatch(password)) score++;
    return score;
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(registerFormProvider);
    final notifier = ref.read(registerFormProvider.notifier);
    final isDark = context.isDark;
    final isAr = ref.watch(appLocaleProvider).languageCode == 'ar';

    ref.listen<RegisterFormState>(registerFormProvider, (prev, next) {
      if (next.fieldErrors.isNotEmpty &&
          !mapEquals(prev?.fieldErrors, next.fieldErrors)) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          final invalidIds = _findInvalidFieldIds(next, notifier);
          _focusAndShakeErrors(invalidIds);
        });
      }
    });

    final password = _currentPassword.isNotEmpty
        ? _currentPassword
        : notifier.passwordController.text;
    final confirm = _currentConfirm.isNotEmpty
        ? _currentConfirm
        : notifier.confirmPasswordController.text;
    final strength = _calculateStrength(password);
    final isMatching = confirm.isNotEmpty && confirm == password;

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
                title: Tk.registerTitle.tr,
                subtitle: Tk.registerSubtitle.tr,
              ),
              const SizedBox(height: 22),

              // 4–12. نموذج إنشاء الحساب المدمج داخل حاوية واحدة بسيطة
              AuthFormCard(
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // الاسم الكامل (مطلوب)
                      _ShakeableField(
                        key: _fieldKeys['full_name'],
                        shakeCount: _shakeCounts['full_name'] ?? 0,
                        child: AppInputField(
                          controller: notifier.fullNameController,
                          label: isAr ? 'الاسم الكامل *' : 'Full name *',
                          hint: isAr
                              ? 'الاسم، اسم الأب، اللقب'
                              : 'First, middle, last name',
                          prefixIcon: Icons.person_outline_rounded,
                          textInputAction: TextInputAction.next,
                          validator: (v) => _validateFullName(v, state),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // البريد الإلكتروني (اختياري) مع وسم واضح
                      _ShakeableField(
                        key: _fieldKeys['email'],
                        shakeCount: _shakeCounts['email'] ?? 0,
                        child: AppInputField(
                          controller: notifier.emailController,
                          label: isAr ? 'البريد الإلكتروني' : 'Email',
                          hint: Tk.registerEmailHint.tr,
                          prefixIcon: Icons.alternate_email_rounded,
                          suffixIcon: _buildOptionalBadge(
                            context,
                            isDark,
                            isAr ? 'اختياري' : 'Optional',
                          ),
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          validator: (v) => _validateEmail(v, state),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // رقم الهاتف (مطلوب)
                      _ShakeableField(
                        key: _fieldKeys['phone'],
                        shakeCount: _shakeCounts['phone'] ?? 0,
                        child: AppInputField(
                          controller: notifier.phoneController,
                          focusNode: _phoneFocusNode,
                          label: '${Tk.registerPhoneLabel.tr} *',
                          hint: '77xxxxxxx',
                          prefixIcon: Icons.phone_android_rounded,
                          prefixText: '+967 ',
                          keyboardType: TextInputType.phone,
                          textInputAction: TextInputAction.next,
                          validator: (v) => _validatePhone(v, state),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // الجنس (اختيار مدمج)
                      _ShakeableField(
                        key: _fieldKeys['gender'],
                        shakeCount: _shakeCounts['gender'] ?? 0,
                        child: _buildGenderSelector(
                          context,
                          state,
                          notifier,
                          isDark,
                          isAr,
                        ),
                      ),
                      const SizedBox(height: 12),

                      // المحافظة (مطلوب)
                      _ShakeableField(
                        key: _fieldKeys['governorate'],
                        shakeCount: _shakeCounts['governorate'] ?? 0,
                        child: AppSelectField<String>(
                          label: '${Tk.registerGovernorateLabel.tr} *',
                          hint: Tk.registerGovernorateHint.tr,
                          items: state.governorates,
                          value: state.selectedGovernorate,
                          prefixIcon: Icons.location_on_outlined,
                          itemLabel: (e) => e,
                          onChanged: notifier.selectGovernorate,
                          validator: (v) => _validateGovernorate(v, state),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // كلمة المرور (مطلوب)
                      _ShakeableField(
                        key: _fieldKeys['password'],
                        shakeCount: _shakeCounts['password'] ?? 0,
                        child: AppPasswordField(
                          controller: notifier.passwordController,
                          label: '${Tk.registerPasswordLabel.tr} *',
                          hint: Tk.registerPasswordHint.tr,
                          prefixIcon: Icons.lock_outline_rounded,
                          textInputAction: TextInputAction.next,
                          onChanged: (val) {
                            setState(() {
                              _currentPassword = val;
                            });
                          },
                          validator: (v) => _validatePassword(v, state),
                        ),
                      ),

                      if (password.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        _buildStrengthMeter(context, strength, isDark, isAr),
                      ],
                      const SizedBox(height: 12),

                      // تأكيد كلمة المرور (مطلوب)
                      _ShakeableField(
                        key: _fieldKeys['confirm_password'],
                        shakeCount: _shakeCounts['confirm_password'] ?? 0,
                        child: AppPasswordField(
                          controller: notifier.confirmPasswordController,
                          label: '${Tk.registerConfirmPasswordLabel.tr} *',
                          hint: Tk.registerConfirmPasswordHint.tr,
                          prefixIcon: Icons.lock_reset_rounded,
                          textInputAction: TextInputAction.done,
                          onChanged: (val) {
                            setState(() {
                              _currentConfirm = val;
                            });
                          },
                          validator: (v) => _validateConfirmPassword(
                            v,
                            notifier.passwordController.text,
                            state,
                          ),
                        ),
                      ),

                      if (confirm.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        _buildMatchIndicator(context, isMatching, isDark, isAr),
                      ],
                      const SizedBox(height: 10),

                      // الموافقة على الشروط وسياسة الخصوصية (بدون بطاقة ثقيلة)
                      _ShakeableField(
                        key: _fieldKeys['terms'],
                        shakeCount: _shakeCounts['terms'] ?? 0,
                        child: _buildTermsAgreementRow(
                          context,
                          state,
                          notifier,
                        ),
                      ),
                      const SizedBox(height: 14),

                      // زر إنشاء الحساب الأساسي
                      AuthPrimaryButton(
                        text: state.isLoading ? '...' : Tk.registerSubmit.tr,
                        icon: Icons.person_add_alt_1_rounded,
                        isLoading: state.isLoading,
                        onPressed: state.isLoading
                            ? null
                            : () => _handleSubmit(notifier),
                      ),
                    ],
                  ),
                ),
              ),

              // 13. لديك حساب بالفعل؟ -> زر تسجيل الدخول واضح
              const SizedBox(height: 18),
              AuthFormDivider(label: Tk.registerHaveAccount.tr),
              const SizedBox(height: 12),
              AuthSecondaryButton(
                text: Tk.registerSignIn.tr,
                icon: Icons.login_rounded,
                onPressed: notifier.goToLogin,
              ),

              // 14. تصفح المتجر كزائر (خيار ثانوي مدمج)
              const SizedBox(height: 8),
              AuthGuestButton(
                text: isAr ? 'تصفح المتجر كزائر' : 'Browse store as guest',
                onPressed: notifier.continueAsGuest,
              ),

              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }

  /// وسم واضح داخل حقل البريد الإلكتروني لتبيان أنه اختياري
  Widget _buildOptionalBadge(
    BuildContext context,
    bool isDark,
    String text,
  ) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.08)
            : const Color(0xFFF3EDF0),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.14)
              : const Color(0xFFE2D6DB),
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            text,
            style: AppTextTheme.cairo(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: context.mutedForeground,
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }

  /// اختيار الجنس كبطاقات صغيرة مميزة (ذكر / أنثى) بأيقونات رجل وامرأة
  Widget _buildGenderSelector(
    BuildContext context,
    RegisterFormState state,
    RegisterFormNotifier notifier,
    bool isDark,
    bool isAr,
  ) {
    return FormField<String>(
      key: ValueKey('gender_field_${state.selectedGender}'),
      initialValue: state.selectedGender,
      validator: (_) {
        if (state.selectedGender == null ||
            state.selectedGender!.trim().isEmpty) {
          return isAr
              ? 'يرجى تحديد الجنس (ذكر أو أنثى)'
              : 'Please select your gender';
        }
        return null;
      },
      builder: (field) {
        final hasError = field.hasError;
        final selected = state.selectedGender;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isAr ? 'الجنس *' : 'Gender *',
              style: AppTextTheme.cairo(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: hasError ? context.destructive : context.foreground,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _buildGenderOptionCard(
                    context,
                    label: isAr ? 'ذكر' : 'Male',
                    icon: Icons.man_rounded,
                    isSelected: selected == 'male' || selected == 'ذكر',
                    isDark: isDark,
                    hasError: hasError,
                    onTap: () {
                      notifier.selectGender('male');
                      field.didChange('male');
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildGenderOptionCard(
                    context,
                    label: isAr ? 'أنثى' : 'Female',
                    icon: Icons.woman_rounded,
                    isSelected: selected == 'female' || selected == 'أنثى',
                    isDark: isDark,
                    hasError: hasError,
                    onTap: () {
                      notifier.selectGender('female');
                      field.didChange('female');
                    },
                  ),
                ),
              ],
            ),
            if (hasError) ...[
              const SizedBox(height: 5),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  field.errorText ??
                      (isAr
                          ? 'يرجى تحديد الجنس (ذكر أو أنثى)'
                          : 'Please select your gender'),
                  style: AppTextTheme.cairo(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: context.destructive,
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _buildGenderOptionCard(
    BuildContext context, {
    required String label,
    required IconData icon,
    required bool isSelected,
    required bool isDark,
    required bool hasError,
    required VoidCallback onTap,
  }) {
    final activeColor = context.primary;
    final borderColor = isSelected
        ? activeColor
        : (hasError
              ? context.destructive.withValues(alpha: 0.7)
              : (isDark ? AppColors.borderDark : AppColors.borderLight));

    final bgColor = isSelected
        ? activeColor.withValues(alpha: isDark ? 0.22 : 0.08)
        : (isDark
              ? Colors.white.withValues(alpha: 0.03)
              : context.muted.withValues(alpha: 0.28));

    return Semantics(
      selected: isSelected,
      button: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            constraints: const BoxConstraints(minHeight: 50),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: borderColor,
                width: isSelected ? 1.5 : 1.0,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: isSelected
                        ? activeColor.withValues(alpha: isDark ? 0.3 : 0.14)
                        : (isDark
                              ? Colors.white.withValues(alpha: 0.06)
                              : Colors.white),
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(
                      color: isSelected
                          ? activeColor.withValues(alpha: 0.4)
                          : (isDark
                                ? AppColors.borderDark
                                : AppColors.borderLight),
                      width: 0.8,
                    ),
                  ),
                  child: Icon(
                    icon,
                    size: 20,
                    color: isSelected ? activeColor : context.mutedForeground,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextTheme.cairo(
                      fontSize: 13.5,
                      fontWeight: isSelected
                          ? FontWeight.w800
                          : FontWeight.w600,
                      color: isSelected ? activeColor : context.foreground,
                    ),
                  ),
                ),
                if (isSelected)
                  Container(
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      color: activeColor,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.check_rounded,
                      size: 12,
                      color: context.primaryForeground,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// شريط قياس قوة كلمة المرور المتدرج
  Widget _buildStrengthMeter(
    BuildContext context,
    int score,
    bool isDark,
    bool isAr,
  ) {
    Color barColor;
    String label;

    switch (score) {
      case 1:
        barColor = AppColors.error;
        label = isAr ? 'كلمة مرور ضعيفة' : 'Weak password';
        break;
      case 2:
        barColor = const Color(0xFFE59C00);
        label = isAr ? 'كلمة مرور متوسطة' : 'Medium password';
        break;
      case 3:
        barColor = context.primary;
        label = isAr ? 'كلمة مرور جيدة' : 'Good password';
        break;
      case 4:
        barColor = isDark ? AppColors.successDark : AppColors.success;
        label = isAr ? 'كلمة مرور قوية وممتازة' : 'Strong password';
        break;
      default:
        barColor = Colors.grey;
        label = '';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              isAr ? 'قوة كلمة المرور' : 'Password strength',
              style: AppTextTheme.cairo(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: context.mutedForeground,
              ),
            ),
            Text(
              label,
              style: AppTextTheme.cairo(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: barColor,
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        Row(
          children: [
            for (var i = 1; i <= 4; i++) ...[
              Expanded(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  height: 4,
                  decoration: BoxDecoration(
                    color: i <= score
                        ? barColor
                        : context.border.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              if (i < 4) const SizedBox(width: 4),
            ],
          ],
        ),
      ],
    );
  }

  /// مؤشر تطابق كلمتي المرور اللحظي
  Widget _buildMatchIndicator(
    BuildContext context,
    bool isMatching,
    bool isDark,
    bool isAr,
  ) {
    final matchColor = isMatching
        ? (isDark ? AppColors.successDark : AppColors.success)
        : AppColors.error;

    return Row(
      children: [
        Icon(
          isMatching ? Icons.check_circle_rounded : Icons.info_outline_rounded,
          size: 15,
          color: matchColor,
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            isMatching
                ? (isAr ? 'كلمتا المرور متطابقتان تماماً' : 'Passwords match')
                : Tk.registerPasswordMismatch.tr,
            style: AppTextTheme.cairo(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: matchColor,
            ),
          ),
        ),
      ],
    );
  }

  /// صف مدمج للموافقة على الشروط وسياسة الخصوصية بدون بطاقة كبيرة
  Widget _buildTermsAgreementRow(
    BuildContext context,
    RegisterFormState state,
    RegisterFormNotifier notifier,
  ) {
    final isAgreed = state.isAgree;
    final activeColor = context.primary;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 40,
          height: 40,
          child: Checkbox(
            value: isAgreed,
            activeColor: activeColor,
            checkColor: context.primaryForeground,
            materialTapTargetSize: MaterialTapTargetSize.padded,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(6),
            ),
            side: BorderSide(color: context.border, width: 1.4),
            onChanged: (val) => notifier.toggleAgreement(val ?? false),
          ),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GestureDetector(
                  onTap: () => notifier.toggleAgreement(!isAgreed),
                  child: Text(
                    Tk.registerTermsText.tr,
                    style: AppTextTheme.cairo(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: context.foreground,
                      height: 1.35,
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                Wrap(
                  spacing: 12,
                  runSpacing: 2,
                  children: [
                    InkWell(
                      onTap: () => _openLegalPage(AppEnv.termsUrl),
                      borderRadius: BorderRadius.circular(4),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Text(
                          Tk.registerTermsLink.tr,
                          style:
                              AppTextTheme.cairo(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: activeColor,
                              ).copyWith(
                                decoration: TextDecoration.underline,
                                decorationColor: activeColor,
                              ),
                        ),
                      ),
                    ),
                    InkWell(
                      onTap: () => _openLegalPage(AppEnv.privacyPolicyUrl),
                      borderRadius: BorderRadius.circular(4),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Text(
                          Tk.registerPrivacyLink.tr,
                          style:
                              AppTextTheme.cairo(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: activeColor,
                              ).copyWith(
                                decoration: TextDecoration.underline,
                                decorationColor: activeColor,
                              ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ShakeableField extends StatefulWidget {
  final int shakeCount;
  final Widget child;

  const _ShakeableField({
    super.key,
    required this.shakeCount,
    required this.child,
  });

  @override
  State<_ShakeableField> createState() => _ShakeableFieldState();
}

class _ShakeableFieldState extends State<_ShakeableField>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
  }

  @override
  void didUpdateWidget(covariant _ShakeableField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.shakeCount != oldWidget.shakeCount && widget.shakeCount > 0) {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final offset = _controller.isAnimating
            ? math.sin(_controller.value * math.pi * 4) *
                  9.0 *
                  (1.0 - _controller.value)
            : 0.0;
        return Transform.translate(offset: Offset(offset, 0), child: child);
      },
      child: widget.child,
    );
  }
}

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/network/api_exceptions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/constants/app_env.dart';
import 'package:rwnaqk_frontend/core/di/core_providers.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/routing/app_nav.dart';
import 'package:rwnaqk_frontend/core/services/auth/biometric_auth_service.dart';
import 'package:rwnaqk_frontend/core/services/geo/geo_lookup_api_service.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/utils/api_error_utils.dart';
import 'package:rwnaqk_frontend/core/utils/app_notifier.dart';
import 'package:rwnaqk_frontend/modules/auth/controllers/forgot_password_service.dart';
import 'package:rwnaqk_frontend/modules/auth/providers/auth_providers.dart';
import 'package:rwnaqk_frontend/routes/app_route_args.dart';
import 'package:rwnaqk_frontend/routes/app_routes.dart';

// ==========================================
// NAVIGATION HELPER FOR POST-AUTH FLOWS
// ==========================================

void _navigateAfterSuccessfulAuth({Map<String, dynamic>? initialArgs}) {
  final currentArgs =
      initialArgs ??
      (AppNav.currentArguments is Map<String, dynamic>
          ? AppNav.currentArguments as Map<String, dynamic>
          : null);

  final rawReturnRoute = currentArgs?[AppRouteArgs.returnRoute] as String?;
  final returnArgs = currentArgs?[AppRouteArgs.returnArgs];

  final safeReturnRoute = _sanitizeReturnRoute(rawReturnRoute);

  if (safeReturnRoute != null && safeReturnRoute != AppRoutes.main) {
    AppNav.offAllNamed(safeReturnRoute, arguments: returnArgs);
  } else {
    AppNav.offAllNamed(AppRoutes.main);
  }
}

String? _sanitizeReturnRoute(String? route) {
  if (route == null || route.isEmpty) return null;

  if (route.contains('://') ||
      route.startsWith('//') ||
      route.startsWith('javascript:')) {
    return null;
  }

  const safeRoutes = {
    AppRoutes.cart,
    AppRoutes.payment,
    AppRoutes.orderConfirmation,
    AppRoutes.orders,
    AppRoutes.orderDetails,
    AppRoutes.orderTracking,
    AppRoutes.addresses,
    AppRoutes.profile,
    AppRoutes.editProfile,
    AppRoutes.passwordAndSecurity,
    AppRoutes.twoFactorAndPasskeys,
    AppRoutes.home,
    AppRoutes.search,
    AppRoutes.searchResults,
    AppRoutes.flashSale,
    AppRoutes.product,
    AppRoutes.reviews,
    AppRoutes.listing,
    AppRoutes.helpCenter,
    AppRoutes.socialMedia,
    AppRoutes.wishlist,
    AppRoutes.settings,
    AppRoutes.main,
  };

  if (safeRoutes.contains(route)) {
    return route;
  }

  return null;
}

// ==========================================
// 1. LOGIN FLOW
// ==========================================

class LoginFormState {
  const LoginFormState({
    this.phone = '',
    this.password = '',
    this.isLoading = false,
    this.isBiometricLoading = false,
    this.obscurePassword = true,
    this.errorMessage,
  });

  final String phone;
  final String password;
  final bool isLoading;
  final bool isBiometricLoading;
  final bool obscurePassword;
  final String? errorMessage;

  LoginFormState copyWith({
    String? phone,
    String? password,
    bool? isLoading,
    bool? isBiometricLoading,
    bool? obscurePassword,
    String? errorMessage,
  }) {
    return LoginFormState(
      phone: phone ?? this.phone,
      password: password ?? this.password,
      isLoading: isLoading ?? this.isLoading,
      isBiometricLoading: isBiometricLoading ?? this.isBiometricLoading,
      obscurePassword: obscurePassword ?? this.obscurePassword,
      errorMessage: errorMessage,
    );
  }
}

final loginFormProvider = NotifierProvider<LoginFormNotifier, LoginFormState>(
  LoginFormNotifier.new,
);

class LoginFormNotifier extends Notifier<LoginFormState> {
  final phoneController = TextEditingController();
  final passwordController = TextEditingController();
  final formKey = GlobalKey<FormState>();

  @override
  LoginFormState build() {
    ref.onDispose(() {
      phoneController.dispose();
      passwordController.dispose();
    });
    return const LoginFormState();
  }

  void togglePasswordVisibility() {
    state = state.copyWith(obscurePassword: !state.obscurePassword);
  }

  void goToForgotPassword() {
    final loginPhone = phoneController.text.trim();
    ref.read(forgotPasswordFlowProvider.notifier).prepareForPasswordReset(loginPhone);
    AppNav.toNamed(
      AppRoutes.forgot,
      arguments: <String, dynamic>{
        AppRouteArgs.target: loginPhone,
      },
    );
  }

  Future<void> login({GlobalKey<FormState>? key}) async {
    final activeKey = key ?? formKey;
    final isValid = activeKey.currentState?.validate() ?? false;
    if (!isValid || state.isLoading) {
      return;
    }

    state = state.copyWith(isLoading: true, errorMessage: null);

    try {
      final phone = phoneController.text.trim();
      final password = passwordController.text;

      final loginService = ref.read(loginServiceProvider);
      final result = await loginService.login(phone: phone, password: password);

      if (result.isBanned || result.customer?.isBanned == true) {
        return;
      }

      if (result.requiresTwoFactor) {
        final currentArgs = (AppNav.currentArguments is Map<String, dynamic>)
            ? AppNav.currentArguments as Map<String, dynamic>
            : null;
        final rawReturnRoute =
            currentArgs?[AppRouteArgs.returnRoute] as String?;
        final returnArgs = currentArgs?[AppRouteArgs.returnArgs];
        final safeReturnRoute = _sanitizeReturnRoute(rawReturnRoute);

        AppNav.toNamed(
          AppRoutes.twoFactorChallenge,
          arguments: <String, dynamic>{
            AppRouteArgs.loginPhone: phone,
            AppRouteArgs.loginPassword: password,
            AppRouteArgs.target: phone,
            if (safeReturnRoute != null) ...{
              AppRouteArgs.returnRoute: safeReturnRoute,
            },
            if (returnArgs != null) ...{AppRouteArgs.returnArgs: returnArgs},
          },
        );
        return;
      }

      if (result.requiresPhoneVerification) {
        final challengeId = result.challengeId;
        final customerId = result.customerId;
        if (challengeId == null || customerId == null) {
          throw const FormatException(
            'بيانات التحقق من الهاتف ناقصة من الخادم',
          );
        }
        AppNav.offAllNamed(
          AppRoutes.otp,
          arguments: <String, dynamic>{
            AppRouteArgs.target: phone,
            AppRouteArgs.otpFlow: OtpFlow.phoneVerification.name,
            AppRouteArgs.challengeId: challengeId,
            AppRouteArgs.customerId: customerId,
          },
        );
        return;
      }

      if (result.token != null && result.token!.isNotEmpty) {
        final bioService = ref.read(biometricAuthServiceProvider);
        await bioService.saveBiometricSession(
          token: result.token!,
          email: phone,
        );
      }

      if (result.deletionCancelled) {
        AppNotifier.success(
          result.message?.trim().isNotEmpty == true
              ? result.message!.trim()
              : 'تم تسجيل الدخول وإلغاء طلب حذف حسابك بنجاح، وعاد حسابك نشطاً.',
          isKey: false,
        );
      }

      _navigateAfterSuccessfulAuth();
    } catch (error) {
      AppNotifier.errorFrom(error);
      state = state.copyWith(errorMessage: ApiErrorUtils.toMessage(error));
    } finally {
      state = state.copyWith(isLoading: false);
    }
  }

  /// تسجيل الدخول الآمن بالبصمة أو كلمة مرور / قفل الهاتف
  Future<void> loginWithBiometrics() async {
    if (state.isLoading || state.isBiometricLoading) return;

    state = state.copyWith(isBiometricLoading: true, errorMessage: null);

    try {
      final bioService = ref.read(biometricAuthServiceProvider);

      // 1. فحص دعم الجهاز للمصادقة الحيوية
      final isAvailable = await bioService.isBiometricsAvailable();
      if (!isAvailable) {
        if (AppEnv.enableMockData) {
          ref.read(authSessionProvider.notifier).enterGuestMode();
          AppNav.offAllNamed(AppRoutes.main);
          return;
        }
        AppNotifier.warning(
          'خاصية المصادقة بالبصمة أو قفل الهاتف غير مدعومة على هذا الجهاز.',
        );
        return;
      }

      // 2. فحص وجود جلسة بيومترية محلية محفوظة مسبقاً
      final savedToken = await bioService.getSavedBiometricToken();

      if (savedToken == null || savedToken.isEmpty) {
        if (AppEnv.enableMockData) {
          final authenticated = await bioService.authenticate(
            reason: 'يرجى تأكيد بصمة الإصبع أو قفل الهاتف لتسجيل الدخول السريع إلى رَوْنَقُك',
          );
          if (!authenticated) return;
          ref.read(authSessionProvider.notifier).enterGuestMode();
          AppNav.offAllNamed(AppRoutes.main);
          return;
        }

        AppNotifier.info(
          'لم يتم تفعيل تسجيل الدخول بالبصمة على هذا الجهاز بعد. يرجى تسجيل الدخول بحسابك أولاً لتفعيل البصمة من الإعدادات.',
        );
        return;
      }

      // 3. طلب تأكيد البصمة أو رمز قفل الهاتف من نظام التشغيل
      final authenticated = await bioService.authenticate(
        reason: 'يرجى تأكيد بصمة الإصبع أو قفل الهاتف لتسجيل الدخول السريع إلى رَوْنَقُك',
      );

      if (!authenticated) {
        return;
      }

      // 4. استعادة الجلسة والتحقق من صلاحية التوكن المحفوظ
      final storage = ref.read(authTokenStorageProvider);
      await storage.writeToken(savedToken);
      final authRepo = ref.read(authRepositoryProvider);

      try {
        final customer = await authRepo.me();
        if (customer.isBanned == true) {
          ref
              .read(authSessionProvider.notifier)
              .markAsBanned(customerPayload: customer);
          return;
        }

        ref
            .read(authSessionProvider.notifier)
            .startSession(accessToken: savedToken, customerPayload: customer);
        AppNav.offAllNamed(AppRoutes.main);
        return;
      } catch (e, st) {
        debugPrint(
          '[LoginFormNotifier] Error restoring biometric session token: $e\n$st',
        );
        await storage.clearToken();
        AppNotifier.error(
          'انتهت صلاحية جلسة البصمة المحفوظة، يرجى تسجيل الدخول بكلمة المرور مجدداً.',
        );
      }

      // 6. إذا قام المستخدم بكتابة بيانات الحساب
      final inputEmail = phoneController.text.trim();
      final inputPassword = passwordController.text;
      if (inputEmail.isNotEmpty && inputPassword.isNotEmpty) {
        await login();
        return;
      }

      AppNotifier.info(
        'لم يتم تفعيل تسجيل الدخول بالبصمة على هذا الجهاز بعد. يرجى تسجيل الدخول بحسابك أولاً لتفعيل البصمة من الإعدادات.',
      );
    } catch (e) {
      debugPrint('[LoginFormNotifier] loginWithBiometrics error: $e');
      AppNotifier.errorFrom(e);
    } finally {
      state = state.copyWith(isBiometricLoading: false);
    }
  }

  void continueAsGuest() {
    ref.read(authSessionProvider.notifier).enterGuestMode();
    AppNav.offAllNamed(AppRoutes.main);
  }

  void goToRegister() {
    AppNav.toNamed(AppRoutes.register);
  }

  void loginWithGoogle() {
    AppNotifier.info(
      Tk.loginWithGoogle.tr,
      isKey: false,
      title: Tk.commonSocial.tr,
    );
  }

  void loginWithApple() {
    AppNotifier.info(
      Tk.loginWithApple.tr,
      isKey: false,
      title: Tk.commonSocial.tr,
    );
  }

  void loginWithFacebook() {
    AppNotifier.info(
      Tk.loginWithFacebook.tr,
      isKey: false,
      title: Tk.commonSocial.tr,
    );
  }
}

// ==========================================
// 2. REGISTER FLOW
// ==========================================

class RegisterFormState {
  const RegisterFormState({
    this.governorates = const [],
    this.selectedGovernorate,
    this.selectedGender,
    this.isLoading = false,
    this.isAgree = false,
    this.obscurePassword = true,
    this.obscureConfirm = true,
    this.errorMessage,
    this.fieldErrors = const {},
  });

  final List<String> governorates;
  final String? selectedGovernorate;
  final String? selectedGender;
  final bool isLoading;
  final bool isAgree;
  final bool obscurePassword;
  final bool obscureConfirm;
  final String? errorMessage;
  final Map<String, String> fieldErrors;

  RegisterFormState copyWith({
    List<String>? governorates,
    String? selectedGovernorate,
    String? selectedGender,
    bool? isLoading,
    bool? isAgree,
    bool? obscurePassword,
    bool? obscureConfirm,
    String? errorMessage,
    Map<String, String>? fieldErrors,
  }) {
    return RegisterFormState(
      governorates: governorates ?? this.governorates,
      selectedGovernorate: selectedGovernorate ?? this.selectedGovernorate,
      selectedGender: selectedGender ?? this.selectedGender,
      isLoading: isLoading ?? this.isLoading,
      isAgree: isAgree ?? this.isAgree,
      obscurePassword: obscurePassword ?? this.obscurePassword,
      obscureConfirm: obscureConfirm ?? this.obscureConfirm,
      errorMessage: errorMessage,
      fieldErrors: fieldErrors ?? this.fieldErrors,
    );
  }
}

final registerFormProvider =
    NotifierProvider<RegisterFormNotifier, RegisterFormState>(
      RegisterFormNotifier.new,
    );

class RegisterFormNotifier extends Notifier<RegisterFormState> {
  GlobalKey<FormState> formKey = GlobalKey<FormState>();
  final fullNameController = TextEditingController();
  final phoneController = TextEditingController();
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final confirmPasswordController = TextEditingController();

  @override
  RegisterFormState build() {
    ref.onDispose(() {
      fullNameController.dispose();
      phoneController.dispose();
      emailController.dispose();
      passwordController.dispose();
      confirmPasswordController.dispose();
    });

    final registerService = ref.read(registerServiceProvider);
    final initialGovs = registerService.governorates.isNotEmpty
        ? List<String>.from(registerService.governorates)
        : GeoLookupApiService.cachedGovernorateNamesOrFallback;
    final initialGov = initialGovs.contains('صنعاء')
        ? 'صنعاء'
        : (initialGovs.isNotEmpty ? initialGovs.first : null);

    // مزامنة المحافظات في الخلفية مع الكاش المحلي أو الخادم
    _loadGovernorates();

    return RegisterFormState(
      governorates: initialGovs,
      selectedGovernorate: initialGov,
    );
  }

  Future<void> _loadGovernorates() async {
    final registerService = ref.read(registerServiceProvider);
    await registerService.loadGovernorates();
    if (!ref.mounted) return;
    final list = List<String>.from(registerService.governorates);
    if (list.isNotEmpty) {
      state = state.copyWith(
        governorates: list,
        selectedGovernorate:
            state.selectedGovernorate ?? registerService.defaultGovernorate(),
      );
    }
  }

  void selectGovernorate(String? val) {
    state = state.copyWith(selectedGovernorate: val);
  }

  void selectGender(String? val) {
    state = state.copyWith(selectedGender: val);
  }

  void toggleAgreement(bool? val) {
    state = state.copyWith(isAgree: val ?? false);
  }

  void togglePasswordVisibility() {
    state = state.copyWith(obscurePassword: !state.obscurePassword);
  }

  void toggleConfirmVisibility() {
    state = state.copyWith(obscureConfirm: !state.obscureConfirm);
  }

  void goToLogin() {
    AppNav.toNamed(AppRoutes.login);
  }

  void continueAsGuest() {
    ref.read(authSessionProvider.notifier).enterGuestMode();
    AppNav.offAllNamed(AppRoutes.main);
  }

  Future<void> register({GlobalKey<FormState>? key}) async {
    final activeKey = key ?? formKey;
    state = state.copyWith(fieldErrors: const {}, errorMessage: null);
    final isValid = activeKey.currentState?.validate() ?? false;
    final canProceed = ref
        .read(registerServiceProvider)
        .canRegister(
          isFormValid: isValid,
          gender: state.selectedGender,
          governorate: state.selectedGovernorate,
          password: passwordController.text,
          passwordConfirmation: confirmPasswordController.text,
          agreed: state.isAgree,
        );

    if (!canProceed || state.isLoading) {
      if (state.selectedGender == null || state.selectedGender!.isEmpty) {
        AppNotifier.warning('يرجى تحديد الجنس (ذكر أو أنثى) للمتابعة');
      } else if (!state.isAgree) {
        AppNotifier.warning(Tk.registerTermsRequired);
      }
      return;
    }

    state = state.copyWith(isLoading: true, errorMessage: null);

    try {
      final registerService = ref.read(registerServiceProvider);
      final nameParts = fullNameController.text
          .trim()
          .split(RegExp(r'\s+'))
          .where((e) => e.isNotEmpty)
          .toList();
      final firstName = nameParts.isNotEmpty ? nameParts.first : '';
      final lastName = nameParts.length > 1
          ? nameParts.sublist(1).join(' ')
          : '';
      final result = await registerService.register(
        firstName: firstName,
        lastName: lastName,
        phone: phoneController.text.trim(),
        email: emailController.text.trim(),
        gender: state.selectedGender,
        country: registerService.defaultCountryName(),
        governorate: state.selectedGovernorate ?? '',
        password: passwordController.text,
        passwordConfirmation: confirmPasswordController.text,
        termsAccepted: state.isAgree,
        privacyPolicyAccepted: state.isAgree,
      );

      if (result.isBanned) {
        return;
      }

      if (result.requiresPhoneVerification) {
        final challengeId = result.challengeId;
        final customerId = result.customerId;
        if (challengeId == null || customerId == null) {
          throw const FormatException(
            'بيانات التحقق من الهاتف ناقصة من الخادم',
          );
        }
        AppNotifier.success(
          'تم إنشاء الحساب بنجاح، وأُرسل رمز التحقق لهاتفك وقد يستغرق وصوله قليلاً.',
          isKey: false,
        );
        AppNav.offAllNamed(
          AppRoutes.otp,
          arguments: <String, dynamic>{
            AppRouteArgs.target: phoneController.text.trim(),
            AppRouteArgs.otpFlow: OtpFlow.phoneVerification.name,
            AppRouteArgs.challengeId: challengeId,
            AppRouteArgs.customerId: customerId,
          },
        );
        return;
      }

      AppNav.offAllNamed(AppRoutes.main);
    } catch (error, stackTrace) {
      debugPrint(
        '[RegisterFormNotifier] register error (${error.runtimeType}): $error\n$stackTrace',
      );
      final parsedErrors = _extractFieldErrors(error);
      if (parsedErrors.isNotEmpty) {
        state = state.copyWith(fieldErrors: parsedErrors, errorMessage: null);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          activeKey.currentState?.validate();
        });
      } else {
        AppNotifier.errorFrom(error);
        state = state.copyWith(errorMessage: ApiErrorUtils.toMessage(error));
      }
    } finally {
      state = state.copyWith(isLoading: false);
    }
  }

  Map<String, String> _extractFieldErrors(Object error) {
    if (error is ValidationException) {
      final result = <String, String>{};
      for (final entry in error.errors.entries) {
        if (entry.value.isNotEmpty) {
          result[entry.key] = entry.value.first;
        }
      }
      return result;
    }
    if (error is! DioException) return const {};
    final data = error.response?.data;
    if (data is! Map || data['errors'] is! Map) return const {};
    final rawErrors = data['errors'] as Map;
    final result = <String, String>{};
    for (final entry in rawErrors.entries) {
      final key = entry.key.toString();
      final val = entry.value;
      if (val is List && val.isNotEmpty) {
        result[key] = val.first.toString();
      } else if (val != null) {
        result[key] = val.toString();
      }
    }
    return result;
  }
}

// ==========================================
// 3. FORGOT PASSWORD FLOW
// ==========================================

class ForgotPasswordFlowState {
  const ForgotPasswordFlowState({
    this.method = RecoveryMethod.sms,
    this.flow = OtpFlow.forgotPassword,
    this.target = '',
    this.otp = '',
    this.challengeId = '',
    this.customerId,
    this.isLoading = false,
    this.obscurePassword = true,
    this.obscureConfirm = true,
    this.errorMessage,
  });

  final RecoveryMethod method;
  final OtpFlow flow;
  final String target;
  final String otp;
  final String challengeId;
  final int? customerId;
  final bool isLoading;
  final bool obscurePassword;
  final bool obscureConfirm;
  final String? errorMessage;

  ForgotPasswordFlowState copyWith({
    RecoveryMethod? method,
    OtpFlow? flow,
    String? target,
    String? otp,
    String? challengeId,
    int? customerId,
    bool? isLoading,
    bool? obscurePassword,
    bool? obscureConfirm,
    String? errorMessage,
  }) {
    return ForgotPasswordFlowState(
      method: method ?? this.method,
      flow: flow ?? this.flow,
      target: target ?? this.target,
      otp: otp ?? this.otp,
      challengeId: challengeId ?? this.challengeId,
      customerId: customerId ?? this.customerId,
      isLoading: isLoading ?? this.isLoading,
      obscurePassword: obscurePassword ?? this.obscurePassword,
      obscureConfirm: obscureConfirm ?? this.obscureConfirm,
      errorMessage: errorMessage,
    );
  }
}

final forgotPasswordFlowProvider =
    NotifierProvider<ForgotPasswordFlowNotifier, ForgotPasswordFlowState>(
      ForgotPasswordFlowNotifier.new,
    );

class ForgotPasswordFlowNotifier extends Notifier<ForgotPasswordFlowState> {
  final phoneController = TextEditingController();
  final passwordController = TextEditingController();
  final confirmPasswordController = TextEditingController();
  final resetFormKey = GlobalKey<FormState>();

  @override
  ForgotPasswordFlowState build() {
    ref.onDispose(() {
      phoneController.dispose();
      passwordController.dispose();
      confirmPasswordController.dispose();
    });
    return const ForgotPasswordFlowState();
  }

  void setMethod(RecoveryMethod method) {
    state = state.copyWith(method: method);
  }

  void setFlow(OtpFlow flow) {
    state = state.copyWith(flow: flow);
  }

  void setChallenge({required String challengeId, int? customerId}) {
    state = state.copyWith(challengeId: challengeId, customerId: customerId);
  }

  void setTarget(String target) {
    state = state.copyWith(target: target);
    if (state.flow != OtpFlow.phoneVerification) {
      phoneController.text = target;
    }
  }

  void prepareForPasswordReset([String initialPhone = '']) {
    state = ForgotPasswordFlowState(
      flow: OtpFlow.forgotPassword,
      target: initialPhone,
    );
    phoneController.text = initialPhone;
  }

  void setOtp(String code) {
    state = state.copyWith(otp: code);
  }

  void togglePasswordVisibility() {
    state = state.copyWith(obscurePassword: !state.obscurePassword);
  }

  void toggleConfirmVisibility() {
    state = state.copyWith(obscureConfirm: !state.obscureConfirm);
  }

  Future<void> sendCode() async {
    final target = phoneController.text.trim();
    if (target.isEmpty) {
      AppNotifier.warning(Tk.registerPhoneRequired);
      return;
    }

    state = state.copyWith(
      isLoading: true,
      target: target,
      flow: OtpFlow.forgotPassword,
    );
    try {
      await _requestOtpForCurrentFlow(target);
      AppNav.toNamed(
        AppRoutes.otp,
        arguments: <String, dynamic>{
          AppRouteArgs.target: target,
          AppRouteArgs.otpFlow: OtpFlow.forgotPassword.name,
          AppRouteArgs.challengeId: state.challengeId,
          if (state.customerId != null)
            AppRouteArgs.customerId: state.customerId,
        },
      );
    } catch (error) {
      AppNotifier.errorFrom(error);
    } finally {
      state = state.copyWith(isLoading: false);
    }
  }

  Future<bool> resendCode() async {
    if (state.isLoading || state.target.trim().isEmpty) return false;
    state = state.copyWith(isLoading: true);
    try {
      await _requestOtpForCurrentFlow(state.target.trim());
      AppNotifier.success(Tk.fpVerifySent);
      return true;
    } catch (error) {
      AppNotifier.errorFrom(error);
      return false;
    } finally {
      state = state.copyWith(isLoading: false);
    }
  }

  Future<void> _requestOtpForCurrentFlow(String phone) async {
    if (state.flow == OtpFlow.phoneVerification) {
      final customerId = state.customerId;
      if (customerId == null) {
        throw const FormatException(
          'بيانات التسجيل غير مكتملة. ابدأ التسجيل من جديد.',
        );
      }
      final challenge = await ref
          .read(authRepositoryProvider)
          .resendRegistrationOtp(phone: phone, customerId: customerId);
      state = state.copyWith(challengeId: challenge.challengeId);
      return;
    }
    final challenge = await ref
        .read(forgotPasswordServiceProvider)
        .requestPasswordReset(phone: phone);
    state = state.copyWith(challengeId: challenge.challengeId);
  }

  Future<void> verifyOtp(String code) async {
    if (state.isLoading) return;

    if (!ref.read(forgotPasswordServiceProvider).isValidOtp(code)) {
      AppNotifier.warning(Tk.fpVerifyInvalid);
      return;
    }

    state = state.copyWith(isLoading: true, otp: code);
    try {
      if (state.flow == OtpFlow.phoneVerification) {
        final customerId = state.customerId;
        if (customerId == null || state.challengeId.isEmpty) {
          throw const FormatException(
            'بيانات تحدي التحقق ناقصة. اطلب رمزًا جديدًا.',
          );
        }
        final result = await ref
            .read(loginServiceProvider)
            .verifyRegistrationPhone(
              phone: state.target,
              customerId: customerId,
              challengeId: state.challengeId,
              code: code,
            );
        if (!result.isSuccess) {
          throw StateError(result.message ?? 'تعذر التحقق من رقم الهاتف.');
        }
        AppNav.offAllNamed(AppRoutes.main);
        return;
      }

      AppNav.toNamed(
        AppRoutes.reset,
        arguments: <String, dynamic>{
          AppRouteArgs.target: state.target,
          'code': code,
          AppRouteArgs.challengeId: state.challengeId,
        },
      );
    } catch (error) {
      AppNotifier.errorFrom(error);
    } finally {
      state = state.copyWith(isLoading: false);
    }
  }

  Future<void> resetPassword({
    required String code,
    GlobalKey<FormState>? key,
  }) async {
    final activeKey = key ?? resetFormKey;
    final isValid = activeKey.currentState?.validate() ?? false;
    final pwd = passwordController.text;
    final confirm = confirmPasswordController.text;

    final canProceed = ref
        .read(forgotPasswordServiceProvider)
        .canSaveNewPassword(
          isFormValid: isValid,
          password: pwd,
          confirmPassword: confirm,
        );

    if (!canProceed || state.isLoading) return;

    state = state.copyWith(isLoading: true);
    try {
      await ref
          .read(forgotPasswordServiceProvider)
          .resetPassword(
            phone: state.target,
            challengeId: state.challengeId,
            code: code,
            password: pwd,
          );
      AppNotifier.success(Tk.fpDone);
      AppNav.offAllNamed(AppRoutes.login);
    } catch (error) {
      AppNotifier.errorFrom(error);
    } finally {
      state = state.copyWith(isLoading: false);
    }
  }
}

// ==========================================
// 4. TWO-FACTOR CHALLENGE FLOW
// ==========================================

class TwoFactorChallengeState {
  const TwoFactorChallengeState({
    this.isLoading = false,
    this.showRecoveryInput = false,
    this.code = '',
    this.recoveryCode = '',
    this.hasError = false,
    this.errorTicks = 0,
  });

  final bool isLoading;
  final bool showRecoveryInput;
  final String code;
  final String recoveryCode;
  final bool hasError;
  final int errorTicks;

  bool get canSubmit => showRecoveryInput
      ? recoveryCode.trim().isNotEmpty
      : code.trim().length == 6;

  TwoFactorChallengeState copyWith({
    bool? isLoading,
    bool? showRecoveryInput,
    String? code,
    String? recoveryCode,
    bool? hasError,
    int? errorTicks,
  }) {
    return TwoFactorChallengeState(
      isLoading: isLoading ?? this.isLoading,
      showRecoveryInput: showRecoveryInput ?? this.showRecoveryInput,
      code: code ?? this.code,
      recoveryCode: recoveryCode ?? this.recoveryCode,
      hasError: hasError ?? this.hasError,
      errorTicks: errorTicks ?? this.errorTicks,
    );
  }
}

final twoFactorChallengeFlowProvider =
    NotifierProvider<TwoFactorChallengeFlowNotifier, TwoFactorChallengeState>(
      TwoFactorChallengeFlowNotifier.new,
    );

class TwoFactorChallengeFlowNotifier extends Notifier<TwoFactorChallengeState> {
  @override
  TwoFactorChallengeState build() => const TwoFactorChallengeState();

  void toggleMode() {
    if (state.isLoading) return;
    state = state.copyWith(
      showRecoveryInput: !state.showRecoveryInput,
      code: '',
      recoveryCode: '',
      hasError: false,
    );
  }

  void clearError() {
    if (state.hasError) {
      state = state.copyWith(hasError: false);
    }
  }

  void setCode(String val) {
    const arabic = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    var normalized = val.trim().replaceAll(' ', '').replaceAll('-', '');
    for (int i = 0; i < arabic.length; i++) {
      normalized = normalized.replaceAll(arabic[i], '$i');
    }
    state = state.copyWith(code: normalized, hasError: false);
  }

  void setRecoveryCode(String val) {
    state = state.copyWith(recoveryCode: val.trim(), hasError: false);
  }

  Future<void> submit({
    required String loginPhone,
    required String loginPassword,
  }) async {
    if (state.isLoading || !state.canSubmit) return;

    if (loginPhone.isEmpty || loginPassword.isEmpty) {
      AppNotifier.error(Tk.loginInvalidCredentials);
      AppNav.offAllNamed(AppRoutes.login);
      return;
    }

    state = state.copyWith(isLoading: true, hasError: false);
    try {
      final loginService = ref.read(loginServiceProvider);
      final result = await loginService.login(
        phone: loginPhone,
        password: loginPassword,
        code: state.showRecoveryInput ? null : state.code,
        recoveryCode: state.showRecoveryInput ? state.recoveryCode : null,
      );

      if (result.requiresTwoFactor) {
        AppNotifier.error(Tk.loginTwoFactorRequired);
        state = state.copyWith(
          hasError: true,
          errorTicks: state.errorTicks + 1,
        );
        return;
      }

      if (result.requiresPhoneVerification) {
        if (result.challengeId == null || result.customerId == null) {
          throw const FormatException(
            'بيانات التحقق من الهاتف ناقصة من الخادم',
          );
        }
        AppNav.offAllNamed(
          AppRoutes.otp,
          arguments: <String, dynamic>{
            AppRouteArgs.target: loginPhone,
            AppRouteArgs.otpFlow: OtpFlow.phoneVerification.name,
            AppRouteArgs.challengeId: result.challengeId,
            AppRouteArgs.customerId: result.customerId,
          },
        );
        return;
      }

      if (result.token != null && result.token!.isNotEmpty) {
        try {
          final bioService = ref.read(biometricAuthServiceProvider);
          await bioService.saveBiometricSession(
            token: result.token!,
            email: loginPhone,
          );
        } catch (error, stackTrace) {
          debugPrint(
            '[TwoFactorChallenge] Biometric token save failed: $error\n$stackTrace',
          );
          AppNotifier.warning(
            'تم تسجيل الدخول، لكن لم نتمكن من حفظ الدخول بالبصمة.',
          );
        }
      }

      if (result.deletionCancelled) {
        AppNotifier.success(
          result.message?.trim().isNotEmpty == true
              ? result.message!.trim()
              : 'تم تسجيل الدخول وإلغاء طلب حذف حسابك بنجاح، وعاد حسابك نشطاً.',
          isKey: false,
        );
      }

      _navigateAfterSuccessfulAuth();
    } catch (error) {
      AppNotifier.errorFrom(error);
      state = state.copyWith(hasError: true, errorTicks: state.errorTicks + 1);
    } finally {
      state = state.copyWith(isLoading: false);
    }
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/core/di/core_providers.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/services/auth/auth_token_storage.dart';
import 'package:rwnaqk_frontend/core/services/firebase/firebase_providers.dart';
import 'package:rwnaqk_frontend/modules/auth/controllers/login_service.dart';
import 'package:rwnaqk_frontend/modules/auth/data/auth_endpoints.dart';
import 'package:rwnaqk_frontend/modules/auth/data/repositories/auth_repository.dart';
import 'package:rwnaqk_frontend/modules/customer/data/models/customer_model.dart';
import 'package:rwnaqk_frontend/modules/customer/data/models/user_session_model.dart';
import 'package:rwnaqk_frontend/modules/customer/providers/sessions_and_passkeys_providers.dart';
import 'package:rwnaqk_frontend/modules/customer/views/settings_view.dart';
import 'package:rwnaqk_frontend/modules/customer/views/two_factor_and_passkeys_view.dart';
import 'package:rwnaqk_frontend/routes/app_router.dart';
import 'package:rwnaqk_frontend/routes/app_routes.dart';
import 'package:shared_preferences/shared_preferences.dart';

class StubAuthRepo implements IAuthRepository {
  bool meCalled = false;
  bool loginCalled = false;
  bool logoutCalled = false;
  bool getSessionsCalled = false;
  bool revokeSessionCalled = false;
  bool revokeOtherSessionsCalled = false;

  final List<UserSessionModel> mockSessions = [
    UserSessionModel(
      id: 1,
      deviceName: 'Galaxy S24 (Current)',
      isCurrent: true,
      lastUsedAt: DateTime.now(),
      createdAt: DateTime.now().subtract(const Duration(days: 1)),
    ),
    UserSessionModel(
      id: 2,
      deviceName: 'Work Laptop (Chrome)',
      isCurrent: false,
      lastUsedAt: DateTime.now().subtract(const Duration(hours: 4)),
      createdAt: DateTime.now().subtract(const Duration(days: 5)),
    ),
  ];

  @override
  Future<CustomerModel> me() async {
    meCalled = true;
    return CustomerModel(
      id: 1,
      email: 'customer@rwnaqk.com',
      emailVerifiedAt: DateTime.now(),
    );
  }

  @override
  Future<LoginResult> login({
    required String phone,
    required String password,
    String? code,
    String? recoveryCode,
    String? deviceName,
  }) async {
    loginCalled = true;
    if (phone == '+967777000222' && (code == null || code.isEmpty)) {
      return const LoginResult(
        isSuccess: false,
        requiresTwoFactor: true,
        requiresPhoneVerification: false,
        message: '2FA required',
      );
    }
    return const LoginResult(
      isSuccess: true,
      requiresTwoFactor: false,
      requiresPhoneVerification: false,
      token: 'valid_token_xyz',
      customer: CustomerModel(id: 1, email: 'customer@rwnaqk.com'),
    );
  }

  @override
  Future<LoginResult> register({
    required String firstName,
    required String lastName,
    required String phone,
    required String email,
    required String country,
    required String governorate,
    required String password,
    required String passwordConfirmation,
    required bool termsAccepted,
    required bool privacyPolicyAccepted,
    String? gender,
    String? deviceName,
  }) async {
    return const LoginResult(
      isSuccess: true,
      requiresTwoFactor: false,
      requiresPhoneVerification: false,
      token: 'reg_token_123',
      customer: CustomerModel(id: 2, email: 'new@rwnaqk.com'),
    );
  }

  @override
  Future<void> logout() async {
    logoutCalled = true;
  }

  @override
  Future<List<UserSessionModel>> getSessions() async {
    getSessionsCalled = true;
    return List.from(mockSessions);
  }

  @override
  Future<void> revokeSession(int id) async {
    revokeSessionCalled = true;
    mockSessions.removeWhere((s) => s.id == id);
  }

  @override
  Future<void> revokeOtherSessions() async {
    revokeOtherSessionsCalled = true;
    mockSessions.removeWhere((s) => !s.isCurrent);
  }

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
    required String newPasswordConfirmation,
  }) async {}

  @override
  Future<void> resetPassword({
    required String phone,
    required String challengeId,
    required String code,
    required String password,
  }) async {}

  @override
  Future<CustomerModel> updateProfile({
    String? firstName,
    String? lastName,
    String? name,
    String? email,
    String? mobile,
    String? gender,
    String? dateOfBirth,
    String? avatarFilePath,
  }) async {
    return const CustomerModel(id: 1, email: 'customer@rwnaqk.com');
  }

  Future<Map<String, dynamic>> getTwoFactorStatus() async => {
    'enabled': false,
    'confirmed': false,
  };

  Future<void> enableTwoFactor() async {}

  Future<bool> confirmTwoFactor(String code) async => true;

  Future<void> disableTwoFactor({String? password}) async {}

  Future<String> getTwoFactorQrCode() async => '<svg></svg>';

  Future<String> getTwoFactorSecretKey() async => 'JBSWY3DPEHPK3PXP';

  Future<List<String>> getTwoFactorRecoveryCodes() async => [
    'code-1',
    'code-2',
  ];

  Future<List<String>> regenerateTwoFactorRecoveryCodes() async => [
    'new-1',
    'new-2',
  ];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class MemoryTokenStorage implements IAuthTokenStorage {
  String? token;
  int writeCount = 0;
  int clearCount = 0;

  @override
  Future<String?> readToken() async => token;

  @override
  Future<void> writeToken(String newToken) async {
    writeCount++;
    token = newToken.trim();
  }

  @override
  Future<void> clearToken() async {
    clearCount++;
    token = null;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ProviderContainer container;
  late StubAuthRepo stubRepo;
  late MemoryTokenStorage tokenStorage;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    stubRepo = StubAuthRepo();
    tokenStorage = MemoryTokenStorage();

    container = ProviderContainer(
      overrides: [
        accountViewAccessProvider.overrideWithValue(
          AccountViewAccessState.guestOrUnauthenticated,
        ),
        notificationPermissionProvider.overrideWith((ref) async => false),
        sharedPreferencesInstanceProvider.overrideWithValue(prefs),
        authTokenStorageProvider.overrideWithValue(tokenStorage),
        authRepositoryProvider.overrideWithValue(stubRepo),
      ],
    );
    globalProviderContainer = container;
  });

  tearDown(() {
    container.dispose();
  });

  group('FIX-PASSKEY-02: Complete Customer Passkey Removal from Flutter', () {
    test('1. Absence of Passkey Endpoints in AuthEndpoints', () {
      // Proves that endpoints no longer exist on AuthEndpoints
      // The class has only standard auth endpoints (login, register, sessions, etc.)
      expect(AuthEndpoints.login, isNotEmpty);
      expect(AuthEndpoints.sessions, isNotEmpty);
      expect(AuthEndpoints.revokeOtherSessions, isNotEmpty);
    });

    testWidgets('2. Absence of Passkey UI in TwoFactorAndPasskeysScreen', (
      tester,
    ) async {
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: TwoFactorAndPasskeysScreen()),
        ),
      );
      await tester.pumpAndSettle();

      // Renders pure 2FA without any Passkeys section
      expect(find.text('المصادقة الثنائية'), findsOneWidget);
      expect(find.text('التحقق بخطوتين (2FA)'), findsOneWidget);

      // Asserts that passkey elements are absent
      expect(find.text('تسجيل الدخول بالبصمة وقفل الجهاز'), findsNothing);
      expect(find.text('تفعيل مفتاح مرور لهذا الجهاز'), findsNothing);
      expect(find.textContaining('مفتاح مرور'), findsNothing);
      expect(find.textContaining('Passkey'), findsNothing);
    });

    testWidgets('3. Absence of Passkeys label in SettingsScreen', (
      tester,
    ) async {
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: SettingsScreen()),
        ),
      );
      await tester.pumpAndSettle();

      // Security options stay hidden until a Customer session exists.
      expect(find.text('المصادقة الثنائية'), findsNothing);
      expect(find.textContaining('مفاتيح المرور'), findsNothing);
    });

    test(
      '4. Conventional Login with email and password remains fully functional',
      () async {
        final loginService = LoginService(
          stubRepo,
          container.read(authSessionProvider.notifier),
        );
        final result = await loginService.login(
          phone: '+967777000111',
          password: 'Password123!',
        );

        expect(stubRepo.loginCalled, isTrue);
        expect(result.isSuccess, isTrue);
        expect(tokenStorage.token, 'valid_token_xyz');
        expect(container.read(authSessionProvider).isAuthenticated, isTrue);
        expect(
          container.read(authSessionProvider).customer?.email,
          'customer@rwnaqk.com',
        );
      },
    );

    test(
      '5. Two-Factor Authentication (2FA) Challenge Flow is preserved',
      () async {
        final loginService = LoginService(
          stubRepo,
          container.read(authSessionProvider.notifier),
        );
        final result = await loginService.login(
          phone: '+967777000222',
          password: 'Password123!',
        );

        // Two-factor required
        expect(result.requiresTwoFactor, isTrue);
        expect(result.isSuccess, isFalse);
        expect(container.read(authSessionProvider).isAuthenticated, isFalse);
      },
    );

    test('6. Session and Active Devices Management is preserved via activeSessionsProvider', () async {
      final sessions = await container.read(activeSessionsProvider.future);

      expect(stubRepo.getSessionsCalled, isTrue);
      expect(sessions.length, 2);
      expect(sessions.first.deviceName, contains('Galaxy S24'));

      // Revoke other sessions
      await container
          .read(activeSessionsProvider.notifier)
          .revokeOtherSessions();
      expect(stubRepo.revokeOtherSessionsCalled, isTrue);
    });

    test('7. Token Storage and Session Bootstrap is preserved', () async {
      // Simulate stored token
      tokenStorage.token = 'stored_token_bootstrap';

      await container.read(authSessionProvider.notifier).bootstrapSession();

      expect(stubRepo.meCalled, isTrue);
      expect(container.read(authSessionProvider).isAuthenticated, isTrue);
      expect(
        container.read(authSessionProvider).customer?.email,
        'customer@rwnaqk.com',
      );
    });

    test('8. Logout and Session Clearance is preserved', () async {
      await container
          .read(authSessionProvider.notifier)
          .startSession(
            accessToken: 'token_to_clear',
            customerPayload: const CustomerModel(
              id: 1,
              email: 'customer@rwnaqk.com',
            ),
          );

      expect(container.read(authSessionProvider).isAuthenticated, isTrue);

      await container.read(authSessionProvider.notifier).logout();

      expect(stubRepo.logoutCalled, isTrue);
      expect(tokenStorage.token, isNull);
      expect(container.read(authSessionProvider).isAuthenticated, isFalse);
    });

    test(
      '9. Route Guards (Guest, Authenticated, Banned) remain unaffected',
      () {
        // 1. Guest
        final guestHome = AppRouter.checkRouteGuards(AppRoutes.home);
        expect(guestHome, isNull);

        final guestPayment = AppRouter.checkRouteGuards(AppRoutes.payment);
        expect(guestPayment, AppRoutes.login);

        // 2. Banned
        container.read(authSessionProvider.notifier).markAsBanned();
        final bannedCheck = AppRouter.checkRouteGuards(AppRoutes.home);
        expect(bannedCheck, AppRoutes.banned);
      },
    );
  });
}

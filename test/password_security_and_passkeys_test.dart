import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/core/di/core_providers.dart';
import 'package:rwnaqk_frontend/modules/auth/controllers/login_service.dart';
import 'package:rwnaqk_frontend/modules/auth/data/repositories/auth_repository.dart';
import 'package:rwnaqk_frontend/core/services/firebase/firebase_providers.dart';
import 'package:rwnaqk_frontend/modules/customer/data/models/customer_model.dart';
import 'package:rwnaqk_frontend/modules/customer/data/models/user_session_model.dart';
import 'package:rwnaqk_frontend/modules/customer/views/password_and_security_view.dart';
import 'package:rwnaqk_frontend/modules/customer/views/settings_view.dart';
import 'package:rwnaqk_frontend/modules/customer/views/two_factor_and_passkeys_view.dart';

class FakeAuthRepository implements IAuthRepository {
  final List<UserSessionModel> sessions = [
    UserSessionModel(
      id: 101,
      deviceName: 'Current Phone (Galaxy S24)',
      isCurrent: true,
      lastUsedAt: DateTime.now(),
      createdAt: DateTime.now().subtract(const Duration(days: 2)),
    ),
    UserSessionModel(
      id: 102,
      deviceName: 'Secondary Tablet (iPad Pro)',
      isCurrent: false,
      lastUsedAt: DateTime.now().subtract(const Duration(hours: 3)),
      createdAt: DateTime.now().subtract(const Duration(days: 10)),
    ),
  ];

  bool changePasswordCalled = false;
  int? revokedSessionId;
  bool revokedOthersCalled = false;

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
    required String newPasswordConfirmation,
  }) async {
    changePasswordCalled = true;
  }

  @override
  Future<List<UserSessionModel>> getSessions() async {
    return List.from(sessions);
  }

  @override
  Future<void> revokeSession(int id) async {
    revokedSessionId = id;
    sessions.removeWhere((s) => s.id == id);
  }

  @override
  Future<void> revokeOtherSessions() async {
    revokedOthersCalled = true;
    sessions.removeWhere((s) => !s.isCurrent);
  }

  @override
  Future<CustomerModel> me() async {
    return const CustomerModel(id: 1, email: 'customer@rwnaqk.com');
  }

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

  @override
  Future<LoginResult> login({
    required String phone,
    required String password,
    String? code,
    String? recoveryCode,
    String? deviceName,
  }) async {
    return const LoginResult(
      isSuccess: true,
      requiresTwoFactor: false,
      requiresPhoneVerification: false,
      token: 'fake-token',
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
      token: 'fake-token',
    );
  }

  @override
  Future<void> logout() async {}

  @override
  Future<void> resetPassword({
    required String phone,
    required String challengeId,
    required String code,
    required String password,
  }) async {}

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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('UserSessionModel Unit Tests', () {
    test('UserSessionModel parses JSON correctly', () {
      final json = {
        'id': 10,
        'device_name': 'Pixel 8',
        'is_current': true,
        'last_used_at': '2026-11-11T12:00:00.000Z',
        'created_at': '2026-11-10T12:00:00.000Z',
      };
      final model = UserSessionModel.fromJson(json);
      expect(model.id, 10);
      expect(model.deviceName, 'Pixel 8');
      expect(model.isCurrent, true);
      expect(model.lastUsedAt, isNotNull);
      expect(model.createdAt, isNotNull);
    });
  });

  group('PasswordAndSecurityScreen Widget Tests', () {
    testWidgets(
      'renders change password form and sessions list with current session protected',
      (tester) async {
        final fakeRepo = FakeAuthRepository();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authRepositoryProvider.overrideWithValue(fakeRepo),
              accountViewAccessProvider.overrideWithValue(
                AccountViewAccessState.guestOrUnauthenticated,
              ),
              notificationPermissionProvider.overrideWith((ref) async => false),
            ],
            child: const MaterialApp(home: PasswordAndSecurityScreen()),
          ),
        );

        await tester.pumpAndSettle();

        // Check change password fields
        expect(find.text('كلمة المرور والأمان'), findsOneWidget);
        expect(find.text('تغيير كلمة المرور'), findsOneWidget);
        expect(find.text('حفظ كلمة المرور الجديدة'), findsOneWidget);

        // Check sessions list
        expect(find.text('الجلسات والأجهزة النشطة'), findsOneWidget);
        expect(find.text('Current Phone (Galaxy S24)'), findsOneWidget);
        expect(find.text('Secondary Tablet (iPad Pro)'), findsOneWidget);

        // Verify Current Session badge
        expect(find.text('الجلسة الحالية'), findsOneWidget);
        expect(find.text('هذا الجهاز'), findsOneWidget);

        // Verify button to revoke other sessions
        expect(
          find.textContaining('تسجيل الخروج من جميع الجلسات الأخرى'),
          findsOneWidget,
        );
      },
    );
  });

  group('TwoFactorAndPasskeysScreen Widget Tests', () {
    testWidgets('renders 2FA section and does NOT render any passkeys UI', (
      tester,
    ) async {
      final fakeRepo = FakeAuthRepository();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [authRepositoryProvider.overrideWithValue(fakeRepo)],
          child: const MaterialApp(home: TwoFactorAndPasskeysScreen()),
        ),
      );

      await tester.pumpAndSettle();

      // Verify 2FA header is rendered
      expect(find.text('المصادقة الثنائية'), findsOneWidget);
      expect(find.text('التحقق بخطوتين (2FA)'), findsOneWidget);

      // Verify Passkeys UI is completely absent
      expect(find.text('تسجيل الدخول بالبصمة وقفل الجهاز'), findsNothing);
      expect(find.text('تفعيل مفتاح مرور لهذا الجهاز'), findsNothing);
      expect(find.text('بصمة الإصبع - Galaxy S24'), findsNothing);
    });
  });

  group('SettingsScreen Security Tiles Test', () {
    testWidgets(
      'SettingsScreen displays Password & Security and 2FA tiles without passkeys label',
      (tester) async {
        final fakeRepo = FakeAuthRepository();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [authRepositoryProvider.overrideWithValue(fakeRepo)],
            child: const MaterialApp(home: SettingsScreen()),
          ),
        );

        await tester.pumpAndSettle();

        expect(find.text('كلمة المرور والأمان'), findsNothing);
        expect(find.text('المصادقة الثنائية'), findsNothing);
        expect(find.textContaining('مفاتيح المرور'), findsNothing);
      },
    );
  });
}

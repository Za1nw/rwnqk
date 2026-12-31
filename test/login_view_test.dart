import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/core/theme/app_theme.dart';
import 'package:rwnaqk_frontend/modules/auth/views/login_view.dart';
import 'package:rwnaqk_frontend/modules/auth/widgets/auth_actions.dart';
import 'package:rwnaqk_frontend/modules/auth/widgets/auth_header.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    dotenv.loadFromString(
      envString:
          'APP_ENV=development\nENABLE_MOCK_DATA=true\nAPI_BASE_URL=https://staging.rawnaqk.test/api/v1',
    );
  });

  Widget buildTestableScreen({
    required ProviderContainer container,
    ThemeMode themeMode = ThemeMode.light,
  }) {
    return UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: themeMode,
        localizationsDelegates: const [
          DefaultMaterialLocalizations.delegate,
          DefaultWidgetsLocalizations.delegate,
        ],
        home: const LoginScreen(),
      ),
    );
  }

  group('LoginScreen Modern Compact UI Tests', () {
    late ProviderContainer container;

    setUp(() {
      container = ProviderContainer();
    });

    tearDown(() {
      container.dispose();
    });

    testWidgets(
      'Renders AuthHeader with logo, removes decorative badges/headers, and shows prominent create account button',
      (tester) async {
        await tester.pumpWidget(buildTestableScreen(container: container));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));

        // Shared header with official horizontal logo
        expect(find.byType(AuthHeader), findsOneWidget);
        expect(find.byType(Image), findsOneWidget);

        // Decorative clutter removed
        expect(find.byIcon(Icons.lock_open_rounded), findsNothing);
        expect(find.text('تسجيل الدخول الآمن'), findsNothing);
        expect(find.text('بيانات الحساب'), findsNothing);

        // Title & concise subtitle
        expect(find.text('مرحباً بعودتك'), findsOneWidget);
        expect(find.text('سجّل دخولك لمتابعة التسوق.'), findsOneWidget);

        // Phone & password fields
        expect(find.byType(TextFormField), findsNWidgets(2));
        expect(find.text('رقم الهاتف'), findsOneWidget);

        // Forgot password
        expect(find.text('نسيت كلمة المرور؟'), findsOneWidget);

        // Primary Sign In button
        expect(find.byType(AuthPrimaryButton), findsOneWidget);
        expect(find.text('تسجيل الدخول'), findsOneWidget);

        // Divider + standalone outlined Create New Account button
        expect(find.byType(AuthFormDivider), findsOneWidget);
        expect(find.text('ليس لديك حساب؟'), findsOneWidget);
        expect(find.byType(AuthSecondaryButton), findsOneWidget);
        expect(find.text('إنشاء حساب جديد'), findsOneWidget);

        // Compact Guest action
        expect(find.byType(AuthGuestButton), findsOneWidget);
        expect(find.text('تصفح المتجر كزائر'), findsOneWidget);
      },
    );

    testWidgets('Renders cleanly without overflow on small phone and dark mode', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        buildTestableScreen(
          container: container,
          themeMode: ThemeMode.dark,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));

      expect(tester.takeException(), isNull);
      expect(find.byType(AuthHeader), findsOneWidget);
      expect(find.text('إنشاء حساب جديد'), findsOneWidget);
    });
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/widgets/app_button.dart';
import 'package:rwnaqk_frontend/modules/auth/providers/auth_flow_providers.dart';
import 'package:rwnaqk_frontend/modules/auth/views/register_view.dart';
import 'package:rwnaqk_frontend/modules/auth/widgets/auth_actions.dart';
import 'package:rwnaqk_frontend/modules/auth/widgets/auth_header.dart';
import 'package:rwnaqk_frontend/modules/auth/widgets/auth_scaffold.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    dotenv.loadFromString(
      envString: 'APP_ENV=development\nENABLE_MOCK_DATA=true\nAPI_BASE_URL=https://staging.rawnaqk.test/api/v1',
    );
  });

  Widget buildTestableScreen({required ProviderContainer container}) {
    return UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(
        localizationsDelegates: [
          DefaultMaterialLocalizations.delegate,
          DefaultWidgetsLocalizations.delegate,
        ],
        home: RegisterScreen(),
      ),
    );
  }

  group('RegisterScreen UI/UX Tests', () {
    late ProviderContainer container;

    setUp(() {
      container = ProviderContainer();
    });

    tearDown(() {
      container.dispose();
    });

    testWidgets(
      'Renders AuthHeader with logo, compact single-card form without redundant pod headers, and clear login/guest actions',
      (tester) async {
        await tester.pumpWidget(buildTestableScreen(container: container));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));

        // 1. Shared header & official horizontal logo
        expect(find.byType(AuthHeader), findsOneWidget);
        expect(find.byType(AuthScaffold), findsOneWidget);
        expect(find.byType(Image), findsOneWidget);
        expect(find.text('أهلاً بك في رونقك'), findsOneWidget);
        expect(find.text('أنشئ حسابك وابدأ التسوق.'), findsOneWidget);

        // 2. Redundant pod headers & duplicate English gender labels removed
        expect(find.text('البيانات الشخصية والاتصال'), findsNothing);
        expect(find.text('الأمان وكلمة المرور'), findsNothing);
        expect(find.text('Male'), findsNothing);
        expect(find.text('Female'), findsNothing);

        // 3. Verify all 5 TextFormField fields (Full Name, Email, Phone, Pass, Confirm)
        expect(find.byType(TextFormField), findsNWidgets(5));
        expect(find.text('الاسم الكامل *'), findsOneWidget);
        expect(find.text('البريد الإلكتروني'), findsOneWidget);
        expect(find.text('اختياري'), findsOneWidget);

        // 4. Verify Checkbox terms agreement, clear Login action, and compact Guest action
        expect(find.byType(Checkbox), findsOneWidget);
        expect(find.byType(AuthSecondaryButton), findsOneWidget);
        expect(find.text('لديك حساب بالفعل؟'), findsOneWidget);
        expect(find.byType(AuthGuestButton), findsOneWidget);
        expect(find.text('تصفح المتجر كزائر'), findsOneWidget);
      },
    );

    testWidgets(
      'Typing password dynamically displays strength meter and match indicator',
      (tester) async {
        await tester.pumpWidget(buildTestableScreen(container: container));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 700));

        final textFields = find.byType(TextFormField);

        // Index 3 is Password field, Index 4 is Confirm Password field
        await tester.enterText(textFields.at(3), 'SecretP@ss123');
        await tester.pump(const Duration(milliseconds: 100));

        // Strength meter should appear
        expect(find.text('قوة كلمة المرور'), findsOneWidget);
        expect(find.text('كلمة مرور قوية وممتازة'), findsOneWidget);

        // Enter matching confirm password
        await tester.enterText(textFields.at(4), 'SecretP@ss123');
        await tester.pump(const Duration(milliseconds: 100));

        // Matching checkmark is visible
        expect(find.text('كلمتا المرور متطابقتان تماماً'), findsOneWidget);
      },
    );

    testWidgets(
      'Renders gender selector with male and female options, and updates state on tap',
      (tester) async {
        await tester.pumpWidget(buildTestableScreen(container: container));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 700));

        // 1. Verify Gender header & options exist with man/woman icons
        expect(find.text('الجنس *'), findsOneWidget);
        expect(find.text('ذكر'), findsOneWidget);
        expect(find.text('أنثى'), findsOneWidget);
        expect(find.byIcon(Icons.man_rounded), findsOneWidget);
        expect(find.byIcon(Icons.woman_rounded), findsOneWidget);

        // Initially no gender selected
        expect(container.read(registerFormProvider).selectedGender, isNull);

        // 2. Tap Male option
        await tester.ensureVisible(find.text('ذكر'));
        await tester.tap(find.text('ذكر'));
        await tester.pump();
        expect(container.read(registerFormProvider).selectedGender, 'male');

        // 3. Tap Female option
        await tester.ensureVisible(find.text('أنثى'));
        await tester.tap(find.text('أنثى'));
        await tester.pump();
        expect(container.read(registerFormProvider).selectedGender, 'female');
      },
    );

    testWidgets(
      'Phone number validator rejects invalid non-Yemeni phone numbers',
      (tester) async {
        await tester.pumpWidget(buildTestableScreen(container: container));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 700));

        final textFields = find.byType(TextFormField);
        // Index 2 is Phone field (0: Full Name, 1: Email, 2: Phone)
        final phoneField = textFields.at(2);

        // Enter invalid non-Yemeni phone number (e.g. Saudi Arabia 0512345678)
        await tester.enterText(phoneField, '0512345678');
        await tester.pump();

        // Submit form or trigger validation
        final formState = tester.state<FormState>(find.byType(Form));
        final isValid = formState.validate();
        await tester.pump();

        expect(isValid, isFalse);
        expect(
          find.text(
            'يرجى إدخال رقم هاتف يمني صالح (يبدأ بـ 77، 78، 73، 71، أو 70)',
          ),
          findsOneWidget,
        );

        // Enter valid Yemeni phone number
        await tester.enterText(phoneField, '771234567');
        await tester.pump();
        formState.validate();
        await tester.pump();

        expect(
          find.text(
            'يرجى إدخال رقم هاتف يمني صالح (يبدأ بـ 77، 78، 73، 71، أو 70)',
          ),
          findsNothing,
        );
      },
    );

    testWidgets(
      'Submitting while scrolled down scrolls back to first invalid field and shakes it',
      (tester) async {
        await tester.pumpWidget(buildTestableScreen(container: container));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 700));

        final scrollable = find.byType(Scrollable).first;
        final submitBtn = find.widgetWithText(AppButton, Tk.registerSubmit.tr);
        await tester.scrollUntilVisible(submitBtn, 300, scrollable: scrollable);
        await tester.pumpAndSettle();

        final scrollState = tester.state<ScrollableState>(scrollable);
        final offsetBeforeSubmit = scrollState.position.pixels;
        expect(offsetBeforeSubmit, greaterThan(100));

        await tester.tap(submitBtn);
        await tester.pump();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        // Scrollable must have scrolled back toward the first invalid input (first_name).
        expect(scrollState.position.pixels, lessThan(offsetBeforeSubmit));
        // Shake Transform must exist and animate cleanly without errors.
        expect(find.byType(Transform), findsWidgets);
      },
    );

    testWidgets(
      'Opening RegisterScreen with focusPhone argument focuses the phone input',
      (tester) async {
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              localizationsDelegates: const [
                DefaultMaterialLocalizations.delegate,
                DefaultWidgetsLocalizations.delegate,
              ],
              onGenerateRoute: (_) => MaterialPageRoute<void>(
                settings: const RouteSettings(
                  arguments: <String, dynamic>{'focusPhone': true},
                ),
                builder: (_) => const RegisterScreen(),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 700));

        // Phone is TextFormField index 2 (0: Full Name, 1: Email, 2: Phone).
        final phoneEditable = tester.widget<EditableText>(
          find.descendant(
            of: find.byType(TextFormField).at(2),
            matching: find.byType(EditableText),
          ),
        );
        expect(phoneEditable.focusNode.hasFocus, isTrue);
      },
    );
  });
}

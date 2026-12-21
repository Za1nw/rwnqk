import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/modules/onboarding/views/onboarding_view.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
    'OnboardingScreen renders logo, 3D arch slides without step pills, and advances cleanly in Light & Dark',
    (tester) async {
      SharedPreferences.setMockInitialValues({});

      for (final brightness in [Brightness.light, Brightness.dark]) {
        await tester.binding.setSurfaceSize(const Size(400, 800));

        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: ThemeData(brightness: brightness),
              home: Directionality(
                textDirection: TextDirection.rtl,
                child: OnboardingScreen(key: ValueKey(brightness)),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(ErrorWidget), findsNothing);
        expect(find.text('01 / 03'), findsNothing);
        expect(find.text(Tk.onboardingS1Title.tr), findsOneWidget);
        expect(find.text(Tk.onboardingSkip.tr), findsOneWidget);
        expect(find.byType(Image), findsWidgets);

        await tester.tap(find.text(Tk.onboardingNext.tr));
        await tester.pumpAndSettle();

        expect(find.text(Tk.onboardingS2Title.tr), findsOneWidget);

        await tester.tap(find.text(Tk.onboardingNext.tr));
        await tester.pumpAndSettle();

        expect(find.text(Tk.onboardingS3Title.tr), findsOneWidget);
        expect(find.text(Tk.onboardingSkip.tr), findsNothing);
        expect(find.text(Tk.onboardingGetStarted.tr), findsOneWidget);
        expect(tester.takeException(), isNull);
      }

      await tester.binding.setSurfaceSize(null);
    },
  );
}

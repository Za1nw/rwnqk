import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/modules/customer/widgets/addresses/location_settings_sheet.dart';

void main() {
  Widget buildHost({
    required LocationIssueType issue,
    required ValueChanged<bool> onResult,
  }) {
    return MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: ElevatedButton(
                onPressed: () async {
                  final result = await showLocationSettingsSheet(
                    context,
                    issue: issue,
                  );
                  onResult(result);
                },
                child: const Text('فتح'),
              ),
            ),
          ),
        ),
      ),
    );
  }

  group('showLocationSettingsSheet', () {
    testWidgets('returns true when user taps open location settings', (
      tester,
    ) async {
      bool? result;
      await tester.pumpWidget(
        buildHost(
          issue: LocationIssueType.serviceDisabled,
          onResult: (value) => result = value,
        ),
      );

      await tester.tap(find.text('فتح'));
      await tester.pumpAndSettle();

      expect(find.text('تشغيل خدمة الموقع (GPS)'), findsOneWidget);
      expect(find.text('فتح إعدادات الموقع'), findsOneWidget);

      await tester.tap(find.text('فتح إعدادات الموقع'));
      await tester.pumpAndSettle();

      expect(result, isTrue);
    });

    testWidgets('returns false when user chooses manual selection', (
      tester,
    ) async {
      bool? result;
      await tester.pumpWidget(
        buildHost(
          issue: LocationIssueType.serviceDisabled,
          onResult: (value) => result = value,
        ),
      );

      await tester.tap(find.text('فتح'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('لاحقاً، سأحدد يدوياً على الخريطة'));
      await tester.pumpAndSettle();

      expect(result, isFalse);
    });

    testWidgets('shows app settings copy when permission is denied forever', (
      tester,
    ) async {
      bool? result;
      await tester.pumpWidget(
        buildHost(
          issue: LocationIssueType.permissionDeniedForever,
          onResult: (value) => result = value,
        ),
      );

      await tester.tap(find.text('فتح'));
      await tester.pumpAndSettle();

      expect(find.text('السماح بالوصول إلى الموقع'), findsOneWidget);
      expect(find.text('فتح إعدادات التطبيق'), findsOneWidget);

      await tester.tap(find.text('فتح إعدادات التطبيق'));
      await tester.pumpAndSettle();

      expect(result, isTrue);
    });
  });
}

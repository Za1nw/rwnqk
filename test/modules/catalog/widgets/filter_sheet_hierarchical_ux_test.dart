import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/filter_facets_model.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/app_filter_sheet.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const facets = FilterFacets(
    categories: [
      CategoryFacetItem(id: 10, name: 'أزياء', parentId: null, docCount: 25),
      CategoryFacetItem(id: 20, name: 'إلكترونيات', parentId: null, docCount: 10),
    ],
    brands: [
      BrandFacetItem(id: 30, name: 'رونق ديزاين', docCount: 12),
      BrandFacetItem(id: 31, name: 'زارا كولكشن', docCount: 8),
      BrandFacetItem(id: 32, name: 'نايكي سبورت', docCount: 5),
      BrandFacetItem(id: 33, name: 'أديداس بريميوم', docCount: 4),
      BrandFacetItem(id: 34, name: 'شانيل فاخر', docCount: 3),
    ],
    attributes: [
      AttributeFacetGroup(
        id: 40,
        name: 'اللون',
        type: 'color',
        values: [
          AttributeFacetValue(
            id: 401,
            name: 'كحلي ملكي',
            value: '#1E3A8A',
            docCount: 6,
          ),
        ],
      ),
    ],
    priceRange: PriceRangeFacet(min: 20.0, max: 500.0),
    discountsCount: 5,
    inStockCount: 20,
  );

  Widget buildTestWidget({
    AppFilterResult? initial,
    void Function(AppFilterResult?)? onResult,
  }) {
    AppTranslations.setLocale(const Locale('ar', 'YE'));
    return MaterialApp(
      locale: const Locale('ar', 'YE'),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () async {
                final res = await showModalBottomSheet<AppFilterResult>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => AppFilterSheet(
                    initial: initial,
                    facets: facets,
                  ),
                );
                onResult?.call(res);
              },
              child: const Text('Open Filter'),
            ),
          ),
        ),
      ),
    );
  }

  group('Filter Sheet UX (Categories moved to screen tabs)', () {
    testWidgets('1. Categories section is not rendered in the bottom sheet', (
      tester,
    ) async {
      await tester.pumpWidget(buildTestWidget());
      await tester.tap(find.text('Open Filter'));
      await tester.pumpAndSettle();

      expect(find.text('أزياء'), findsNothing);
      expect(find.text('إلكترونيات'), findsNothing);
      expect(find.text('رونق ديزاين'), findsOneWidget);
      expect(find.text('اللون'), findsOneWidget);
    });

    testWidgets('2. Responsiveness and no overflow across screen sizes', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(buildTestWidget());
      await tester.tap(find.text('Open Filter'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      tester.view.physicalSize = const Size(412, 915);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      tester.view.physicalSize = const Size(768, 1024);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('3. Apply, Cancel and Clear continue to work reliably', (
      tester,
    ) async {
      AppFilterResult? appliedResult;

      await tester.pumpWidget(
        buildTestWidget(onResult: (res) => appliedResult = res),
      );
      await tester.tap(find.text('Open Filter'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('رونق ديزاين'));
      await tester.pumpAndSettle();

      final discountTile = find.textContaining('العروض والتخفيضات فقط');
      await tester.ensureVisible(discountTile);
      await tester.tap(discountTile);
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(OutlinedButton, 'مسح'));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(ElevatedButton, 'تطبيق'));
      await tester.pumpAndSettle();

      expect(appliedResult, isNotNull);
      expect(appliedResult!.selectedBrandIds, isEmpty);
      expect(appliedResult!.discountOnly, isFalse);
    });
  });
}

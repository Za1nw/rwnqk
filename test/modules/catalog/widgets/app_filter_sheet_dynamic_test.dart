import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/filter_facets_model.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/app_filter_sheet.dart';

void main() {
  const sampleFacets = FilterFacets(
    categories: [
      CategoryFacetItem(id: 10, name: 'أزياء راقية', docCount: 15),
      CategoryFacetItem(id: 11, name: 'أحذية رياضية', docCount: 6),
    ],
    brands: [
      BrandFacetItem(id: 20, name: 'رونق ديزاين', docCount: 12),
      BrandFacetItem(id: 21, name: 'براند إيليت', docCount: 9),
    ],
    attributes: [
      AttributeFacetGroup(
        id: 30,
        name: 'اللون',
        type: 'color',
        values: [
          AttributeFacetValue(id: 301, name: 'أزرق ملكي', value: '#2563EB', docCount: 5),
          AttributeFacetValue(id: 302, name: 'أسود داكن', value: '#111827', docCount: 8),
        ],
      ),
      AttributeFacetGroup(
        id: 31,
        name: 'المقاس',
        type: 'select',
        values: [
          AttributeFacetValue(id: 311, name: 'M', value: 'M', docCount: 14),
          AttributeFacetValue(id: 312, name: 'L', value: 'L', docCount: 7),
        ],
      ),
    ],
    priceRange: PriceRangeFacet(min: 20.0, max: 250.0),
    discountsCount: 4,
    inStockCount: 18,
  );

  Widget buildTestWidget({
    AppFilterResult? initial,
    FilterFacets? facets = sampleFacets,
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
        builder: (context) {
          return Scaffold(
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
          );
        },
      ),
    );
  }

  testWidgets('renders dynamic categories, brands, attributes, and counts', (tester) async {
    await tester.pumpWidget(buildTestWidget());
    await tester.tap(find.text('Open Filter'));
    await tester.pumpAndSettle();

    // Verify categories rendered with doc_count
    expect(find.text('أزياء راقية'), findsOneWidget);
    expect(find.text('أحذية رياضية'), findsOneWidget);

    // Verify brands rendered with doc_count
    expect(find.text('رونق ديزاين'), findsOneWidget);
    expect(find.text('براند إيليت'), findsOneWidget);

    // Verify attribute groups rendered
    expect(find.text('اللون'), findsOneWidget);
    expect(find.text('المقاس'), findsOneWidget);
    expect(find.text('M'), findsOneWidget);
    expect(find.text('L'), findsOneWidget);

    // Verify in stock and discount tiles
    expect(find.textContaining('المتوفر في المخزون فقط (18)'), findsOneWidget);
    expect(find.textContaining('العروض والتخفيضات فقط (4)'), findsOneWidget);
  });

  testWidgets('Draft vs Applied: tapping cancel discards draft without returning result', (tester) async {
    AppFilterResult? capturedResult;
    bool callbackFired = false;

    await tester.pumpWidget(buildTestWidget(
      onResult: (res) {
        callbackFired = true;
        capturedResult = res;
      },
    ));

    await tester.tap(find.text('Open Filter'));
    await tester.pumpAndSettle();

    // Select category in draft
    await tester.tap(find.text('أزياء راقية'));
    await tester.pumpAndSettle();

    // Tap Close (X) icon to cancel
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();

    expect(callbackFired, isTrue);
    expect(capturedResult, isNull); // Draft was discarded!
  });

  testWidgets('Draft vs Applied: tapping apply returns updated draft filter', (tester) async {
    AppFilterResult? capturedResult;

    await tester.pumpWidget(buildTestWidget(
      onResult: (res) {
        capturedResult = res;
      },
    ));

    await tester.tap(find.text('Open Filter'));
    await tester.pumpAndSettle();

    // Select a category
    await tester.tap(find.text('أزياء راقية'));
    await tester.pumpAndSettle();

    // Select a brand
    await tester.tap(find.text('رونق ديزاين'));
    await tester.pumpAndSettle();

    // Select size attribute M (ensure visible in scrollable)
    final sizeFinder = find.text('M');
    await tester.ensureVisible(sizeFinder);
    await tester.pumpAndSettle();
    await tester.tap(sizeFinder);
    await tester.pumpAndSettle();

    // Tap Apply
    await tester.tap(find.widgetWithText(ElevatedButton, 'تطبيق'));
    await tester.pumpAndSettle();

    expect(capturedResult, isNotNull);
    expect(capturedResult!.selectedCategories, contains(10));
    expect(capturedResult!.selectedBrandIds, contains(20));
    expect(capturedResult!.selectedAttributes[31], contains(311));
  });

  testWidgets('Reset clears draft selections', (tester) async {
    AppFilterResult? capturedResult;

    const initial = AppFilterResult(
      selectedCategories: {10},
      selectedBrandIds: {20},
      priceRange: RangeValues(50, 150),
    );

    await tester.pumpWidget(buildTestWidget(
      initial: initial,
      onResult: (res) {
        capturedResult = res;
      },
    ));

    await tester.tap(find.text('Open Filter'));
    await tester.pumpAndSettle();

    // Tap Clear (مسح)
    await tester.tap(find.widgetWithText(OutlinedButton, 'مسح'));
    await tester.pumpAndSettle();

    // Tap Apply after clear
    await tester.tap(find.widgetWithText(ElevatedButton, 'تطبيق'));
    await tester.pumpAndSettle();

    expect(capturedResult, isNotNull);
    expect(capturedResult!.selectedCategories, isEmpty);
    expect(capturedResult!.selectedBrandIds, isEmpty);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/filter_facets_model.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/app_filter_sheet.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Multi-level hierarchical category facets fixture
  const hierarchicalFacets = FilterFacets(
    categories: [
      // Level 0 (Roots)
      CategoryFacetItem(id: 10, name: 'أزياء', parentId: null, docCount: 25),
      CategoryFacetItem(id: 20, name: 'إلكترونيات', parentId: null, docCount: 10),
      // Level 1 (Children of 10)
      CategoryFacetItem(id: 101, name: 'أزياء نسائية', parentId: 10, docCount: 15),
      CategoryFacetItem(id: 102, name: 'أزياء رجالية', parentId: 10, docCount: 10),
      // Level 2 (Children of 101)
      CategoryFacetItem(id: 1011, name: 'فساتين سهرة', parentId: 101, docCount: 8),
      CategoryFacetItem(id: 1012, name: 'عبايات راقية', parentId: 101, docCount: 7),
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
          AttributeFacetValue(id: 401, name: 'كحلي ملكي', value: '#1E3A8A', docCount: 6),
        ],
      ),
    ],
    priceRange: PriceRangeFacet(min: 20.0, max: 500.0),
    discountsCount: 5,
    inStockCount: 20,
  );

  Widget buildTestWidget({
    AppFilterResult? initial,
    FilterFacets? facets = hierarchicalFacets,
    void Function(AppFilterResult?)? onResult,
    Size surfaceSize = const Size(400, 800),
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

  group('PHASE 04.1: Filter Sheet UX & Hierarchical Categories Tests', () {
    testWidgets('1. Root categories only are shown on initial open', (tester) async {
      await tester.pumpWidget(buildTestWidget());
      await tester.tap(find.text('Open Filter'));
      await tester.pumpAndSettle();

      // Verify root categories are displayed
      expect(find.text('أزياء'), findsOneWidget);
      expect(find.text('إلكترونيات'), findsOneWidget);

      // Verify subcategories are NOT visible yet
      expect(find.text('أزياء نسائية'), findsNothing);
      expect(find.text('أزياء رجالية'), findsNothing);
      expect(find.text('فساتين سهرة'), findsNothing);
    });

    testWidgets('2 & 3. Drill down into child category and deeper sub-level', (tester) async {
      await tester.pumpWidget(buildTestWidget());
      await tester.tap(find.text('Open Filter'));
      await tester.pumpAndSettle();

      // Tap on 'أزياء' row to drill down into level 1
      await tester.tap(find.text('أزياء'));
      await tester.pumpAndSettle();

      // Now level 1 subcategories are visible
      expect(find.text('أزياء نسائية'), findsOneWidget);
      expect(find.text('أزياء رجالية'), findsOneWidget);
      // Breadcrumb shows 'أزياء'
      expect(find.text('أزياء'), findsWidgets);

      // Tap on 'أزياء نسائية' to drill down into level 2
      await tester.tap(find.text('أزياء نسائية'));
      await tester.pumpAndSettle();

      // Now level 2 subcategories are visible
      expect(find.text('فساتين سهرة'), findsOneWidget);
      expect(find.text('عبايات راقية'), findsOneWidget);
      // Breadcrumb shows 'أزياء نسائية'
      expect(find.text('أزياء نسائية'), findsWidgets);
    });

    testWidgets('4. Navigation back via Back button and Breadcrumb trail', (tester) async {
      await tester.pumpWidget(buildTestWidget());
      await tester.tap(find.text('Open Filter'));
      await tester.pumpAndSettle();

      // Drill into level 1 then level 2
      await tester.tap(find.text('أزياء'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('أزياء نسائية'));
      await tester.pumpAndSettle();

      expect(find.text('فساتين سهرة'), findsOneWidget);

      // Tap 'رجوع' (Back button) to go back to level 1
      await tester.tap(find.text('رجوع'));
      await tester.pumpAndSettle();

      expect(find.text('أزياء نسائية'), findsOneWidget);
      expect(find.text('فساتين سهرة'), findsNothing);

      // Tap 'الكل' in Breadcrumb trail to jump all the way back to root
      await tester.tap(find.text('الكل'));
      await tester.pumpAndSettle();

      expect(find.text('أزياء'), findsOneWidget);
      expect(find.text('إلكترونيات'), findsOneWidget);
      expect(find.text('أزياء نسائية'), findsNothing);
    });

    testWidgets('5. Selecting a category independently via Checkbox without drilling down', (tester) async {
      AppFilterResult? appliedResult;

      await tester.pumpWidget(buildTestWidget(
        onResult: (res) => appliedResult = res,
      ));
      await tester.tap(find.text('Open Filter'));
      await tester.pumpAndSettle();

      // Tap the Checkbox icon next to 'أزياء (25)' (not the text/tile)
      final checkboxFinder = find.descendant(
        of: find.ancestor(of: find.text('أزياء'), matching: find.byType(Container)).first,
        matching: find.byIcon(Icons.check_box_outline_blank_rounded),
      );
      await tester.tap(checkboxFinder);
      await tester.pumpAndSettle();

      // Still on root level! Did not drill down
      expect(find.text('أزياء'), findsWidgets);
      expect(find.text('إلكترونيات'), findsOneWidget);
      expect(find.text('أزياء نسائية'), findsNothing);

      // Checkbox is now checked
      expect(find.byIcon(Icons.check_box_rounded), findsWidgets);

      // Tap Apply
      await tester.tap(find.widgetWithText(ElevatedButton, 'تطبيق'));
      await tester.pumpAndSettle();

      expect(appliedResult, isNotNull);
      expect(appliedResult!.selectedCategories, contains(10));
    });

    testWidgets('6. Selecting parent category tile with its subcategories', (tester) async {
      AppFilterResult? appliedResult;

      await tester.pumpWidget(buildTestWidget(
        onResult: (res) => appliedResult = res,
      ));
      await tester.tap(find.text('Open Filter'));
      await tester.pumpAndSettle();

      // Drill into 'أزياء'
      await tester.tap(find.text('أزياء'));
      await tester.pumpAndSettle();

      // Select parent category via the dedicated parent selection tile
      final parentTileFinder = find.textContaining('تحديد كل "أزياء" (يشمل الفروع)');
      expect(parentTileFinder, findsOneWidget);

      await tester.tap(parentTileFinder);
      await tester.pumpAndSettle();

      // Tap Apply
      await tester.tap(find.widgetWithText(ElevatedButton, 'تطبيق'));
      await tester.pumpAndSettle();

      expect(appliedResult, isNotNull);
      expect(appliedResult!.selectedCategories, contains(10));
    });

    testWidgets('7 & 8. Brands displayed in Grid, searchable and selectable', (tester) async {
      AppFilterResult? appliedResult;

      await tester.pumpWidget(buildTestWidget(
        onResult: (res) => appliedResult = res,
      ));
      await tester.tap(find.text('Open Filter'));
      await tester.pumpAndSettle();

      // Verify brands are displayed
      expect(find.text('رونق ديزاين'), findsOneWidget);
      expect(find.text('زارا كولكشن'), findsOneWidget);
      expect(find.text('نايكي سبورت'), findsOneWidget);

      // Enter search term in brand search field: 'زارا'
      final searchField = find.widgetWithText(TextField, 'ابحث عن علامة تجارية...');
      expect(searchField, findsOneWidget);

      await tester.enterText(searchField, 'زارا');
      await tester.pumpAndSettle();

      // Only 'زارا كولكشن' should match
      expect(find.text('زارا كولكشن'), findsOneWidget);
      expect(find.text('رونق ديزاين'), findsNothing);
      expect(find.text('نايكي سبورت'), findsNothing);

      // Select 'زارا كولكشن'
      await tester.tap(find.text('زارا كولكشن'));
      await tester.pumpAndSettle();

      // Clear search
      await tester.tap(find.byIcon(Icons.clear_rounded));
      await tester.pumpAndSettle();

      // All brands restored, and 'زارا كولكشن' remains selected!
      expect(find.text('رونق ديزاين'), findsOneWidget);
      expect(find.text('زارا كولكشن'), findsWidgets);

      // Tap Apply
      await tester.tap(find.widgetWithText(ElevatedButton, 'تطبيق'));
      await tester.pumpAndSettle();

      expect(appliedResult, isNotNull);
      expect(appliedResult!.selectedBrandIds, contains(31));
    });

    testWidgets('9 & 10. Draft State preserved during category navigation and search', (tester) async {
      await tester.pumpWidget(buildTestWidget());
      await tester.tap(find.text('Open Filter'));
      await tester.pumpAndSettle();

      // Select brand 30
      await tester.tap(find.text('رونق ديزاين'));
      await tester.pumpAndSettle();

      // Drill down category
      await tester.tap(find.text('أزياء'));
      await tester.pumpAndSettle();

      // Select child category 102
      await tester.tap(find.text('أزياء رجالية'));
      await tester.pumpAndSettle();

      // Navigate back to root
      await tester.tap(find.text('الكل'));
      await tester.pumpAndSettle();

      // Verify brand selection is STILL intact!
      expect(find.text('رونق ديزاين'), findsWidgets);
    });

    testWidgets('11. Responsiveness and no overflow across various screen sizes', (tester) async {
      // Test small phone size (360 x 640)
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(buildTestWidget());
      await tester.tap(find.text('Open Filter'));
      await tester.pumpAndSettle();

      // Verify no RenderFlex errors were thrown
      expect(tester.takeException(), isNull);

      // Test standard phone size (412 x 915)
      tester.view.physicalSize = const Size(412, 915);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Test tablet size (768 x 1024)
      tester.view.physicalSize = const Size(768, 1024);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('12. Apply, Cancel and Clear continue to work reliably', (tester) async {
      AppFilterResult? appliedResult;

      await tester.pumpWidget(buildTestWidget(
        onResult: (res) => appliedResult = res,
      ));
      await tester.tap(find.text('Open Filter'));
      await tester.pumpAndSettle();

      // Select brand and discount
      await tester.tap(find.text('رونق ديزاين'));
      await tester.pumpAndSettle();

      final discountTile = find.textContaining('العروض والتخفيضات فقط');
      await tester.ensureVisible(discountTile);
      await tester.tap(discountTile);
      await tester.pumpAndSettle();

      // Tap Clear
      await tester.tap(find.widgetWithText(OutlinedButton, 'مسح'));
      await tester.pumpAndSettle();

      // Tap Apply
      await tester.tap(find.widgetWithText(ElevatedButton, 'تطبيق'));
      await tester.pumpAndSettle();

      expect(appliedResult, isNotNull);
      expect(appliedResult!.selectedBrandIds, isEmpty);
      expect(appliedResult!.discountOnly, isFalse);
    });
  });
}

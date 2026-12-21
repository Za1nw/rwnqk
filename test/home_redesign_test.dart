import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_category_item.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_product_item.dart';
import 'package:rwnaqk_frontend/modules/home/providers/home_providers.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/home_categories_section.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/home_discover_section.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/home_featured_offers_section.dart';

class _StubHomeContentNotifier extends HomeContentNotifier {
  final HomeContentState initialState;
  _StubHomeContentNotifier(this.initialState);

  @override
  HomeContentState build() => initialState;
}

HomeProductItem _product(
  String id, {
  String title = '',
  double price = 100,
  int? discountPercent,
  bool isFlashSale = false,
}) {
  return HomeProductItem(
    id: id,
    originalProductId: id,
    title: title.isEmpty ? 'Product $id' : title,
    imageUrl: '',
    price: price,
    discountPercent: discountPercent,
    isFlashSale: isFlashSale,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('HomeContentState redesign logic', () {
    test('featuredOffers reflects server flashSale directly without client-side filtering', () {
      final state = HomeContentState(
        hasLoaded: true,
        flashSale: [
          _product('1', discountPercent: 20, isFlashSale: true),
        ],
        mostPopular: [
          _product('2', discountPercent: 15),
          _product('3'),
        ],
      );

      expect(state.hasFeaturedOffers, isTrue);
      expect(state.featuredOffers.map((e) => e.id).toList(), ['1']);
    });

    test('hasFeaturedOffers is false when no offers or promo banners exist', () {
      final state = HomeContentState(
        hasLoaded: true,
        mostPopular: [_product('1')],
        newItems: [_product('2')],
      );

      expect(state.hasFeaturedOffers, isFalse);
      expect(state.featuredOffers, isEmpty);
    });

    test('justForYou tab is hidden when server returns empty list', () {
      final newUserState = HomeContentState(
        hasLoaded: true,
        mostPopular: [_product('1')],
        newItems: [_product('2')],
        justForYou: const [],
      );
      expect(newUserState.hasRealPersonalizedRecommendations, isFalse);
      expect(
        newUserState.availableDiscoverTabs,
        [HomeDiscoverTab.mostPopular, HomeDiscoverTab.newItems],
      );
    });

    test('justForYou tab appears when server provides recommendations', () {
      final state = HomeContentState(
        hasLoaded: true,
        mostPopular: [_product('1')],
        newItems: [_product('2')],
        justForYou: [_product('99', title: 'اختيار خاص')],
      );

      expect(state.hasRealPersonalizedRecommendations, isTrue);
      expect(
        state.availableDiscoverTabs,
        [
          HomeDiscoverTab.mostPopular,
          HomeDiscoverTab.newItems,
          HomeDiscoverTab.justForYou,
        ],
      );
    });

    test('discoverProductsFor returns server lists directly without client-side filtering', () {
      final state = HomeContentState(
        hasLoaded: true,
        mostPopular: [_product('1'), _product('2')],
        newItems: [_product('3'), _product('4')],
      );

      expect(
        state.discoverProductsFor(HomeDiscoverTab.mostPopular).map((e) => e.id),
        ['1', '2'],
      );
      expect(
        state.discoverProductsFor(HomeDiscoverTab.newItems).map((e) => e.id),
        ['3', '4'],
      );
    });
  });

  group('Home redesigned widgets', () {
    testWidgets('HomeCategoriesSection caps visible categories to 8', (tester) async {
      final cats = List.generate(
        12,
        (i) => HomeCategoryItem(
          id: '$i',
          name: 'فئة $i',
          count: i + 1,
          imageUrls: const [],
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            homeContentProvider.overrideWith(
              () => _StubHomeContentNotifier(
                HomeContentState(hasLoaded: true, categories: cats),
              ),
            ),
          ],
          child: const MaterialApp(
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(body: HomeCategoriesSection()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('فئة 0'), findsOneWidget);
      expect(find.text('فئة 7'), findsOneWidget);
      expect(find.text('فئة 8'), findsNothing);
    });

    testWidgets('HomeFeaturedOffersSection hides completely when empty', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            homeContentProvider.overrideWith(
              () => _StubHomeContentNotifier(
                const HomeContentState(hasLoaded: true),
              ),
            ),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: HomeFeaturedOffersSection(itemWidth: 160, height: 280),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('عروض مميزة'), findsNothing);
    });

    testWidgets('HomeDiscoverSection switches tabs in RTL without overflow', (tester) async {
      final state = HomeContentState(
        hasLoaded: true,
        mostPopular: [_product('1', title: 'منتج شائع')],
        newItems: [_product('2', title: 'منتج جديد')],
        justForYou: [_product('3', title: 'منتج مقترح')],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            homeContentProvider.overrideWith(
              () => _StubHomeContentNotifier(state),
            ),
          ],
          child: const MaterialApp(
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                body: SingleChildScrollView(
                  child: HomeDiscoverSection(crossAxisCount: 2),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('اكتشف منتجاتنا'), findsOneWidget);
      expect(find.text('منتج شائع'), findsOneWidget);
      expect(find.text('اختيرت لك'), findsOneWidget);

      await tester.tap(find.text('اختيرت لك'));
      await tester.pumpAndSettle();

      expect(find.text('منتج مقترح'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}

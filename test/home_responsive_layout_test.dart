import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/core/utils/app_breakpoints.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/product_collection_item.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_banner_item.dart';
import 'package:rwnaqk_frontend/modules/home/providers/home_providers.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/banner_carousel.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/home_collections_section.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/home_inline_banners_section.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/home_layout.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Home Responsive Layout Tests', () {
    test('AppBreakpoints and HomeLayout scale across phone and tablet', () {
      expect(AppBreakpoints.productGridColumns(390), 2);
      expect(AppBreakpoints.productGridColumns(600), 3);
      expect(AppBreakpoints.productGridColumns(960), 4);
      expect(AppBreakpoints.productGridColumns(1200), 5);

      expect(HomeLayout.horizontalPadding(390), HomeLayout.pageHPadding);
      expect(HomeLayout.horizontalPadding(600), 22);
      expect(HomeLayout.horizontalPadding(1024), 28);
    });

    testWidgets(
      'BannerCarousel constrains single banner width on tablet and avoids overflow',
      (tester) async {
        const singleBanner = [
          HomeBannerItem(
            id: '1',
            titleKey: 'تشكيلة العيد الفاخرة',
            subtitleKey: 'خصومات تصل إلى 30%',
            badgeKey: 'جديد',
            imageUrl: '',
            placements: [BannerPlacements.homeTop],
          ),
        ];

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 1024,
                  child: BannerCarousel(
                    items: singleBanner,
                    index: 0,
                    onChanged: (_) {},
                  ),
                ),
              ),
            ),
          ),
        );

        final pageViewSize = tester.getSize(find.byType(PageView));
        expect(pageViewSize.width, lessThanOrEqualTo(680));
        expect(pageViewSize.height, inInclusiveRange(168, 210));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'BannerCarousel renders long badge, 2-line title and subtitle on compact 360px phone without overflow',
      (tester) async {
        const denseBanner = [
          HomeBannerItem(
            id: 'dense-1',
            titleKey: 'تشكيلة الموسم الفاخرة بخصومات استثنائية',
            subtitleKey: 'تسوقي الآن واستمتعي بعروض حصرية لفترة محدودة جداً',
            badgeKey: 'عرض حصري',
            imageUrl: '',
            placements: [BannerPlacements.homeTop],
          ),
        ];

        await tester.pumpWidget(
          MaterialApp(
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                body: SizedBox(
                  width: 324,
                  child: BannerCarousel(
                    items: denseBanner,
                    index: 0,
                    onChanged: (_) {},
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'BannerCarousel shows multi-card viewport on tablet without overflow',
      (tester) async {
        tester.view.physicalSize = const Size(1024, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        const banners = [
          HomeBannerItem(
            id: '1',
            titleKey: 'عرض الصيف',
            subtitleKey: 'خصم خاص',
            badgeKey: 'حصري',
            imageUrl: '',
            placements: [BannerPlacements.homeTop],
          ),
          HomeBannerItem(
            id: '2',
            titleKey: 'عطور فاخرة',
            subtitleKey: 'إصدارات محدودة',
            badgeKey: 'مميز',
            imageUrl: '',
            placements: [BannerPlacements.homeTop],
          ),
        ];

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 1024,
                  child: BannerCarousel(
                    items: banners,
                    index: 0,
                    onChanged: (_) {},
                  ),
                ),
              ),
            ),
          ),
        );

        final pageView = tester.widget<PageView>(find.byType(PageView));
        expect(pageView.padEnds, isTrue);
        expect(pageView.controller?.viewportFraction, closeTo(0.50, 0.01));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'HomeInlineBannersSection renders split spotlight card for 1 banner and slider for multiple on tablet',
      (tester) async {
        tester.view.physicalSize = const Size(1024, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        const singleSectionBanner = HomeBannerItem(
          id: '10',
          titleKey: 'مجموعة الشتاء',
          subtitleKey: 'أناقة دافئة لكل مناسبة',
          badgeKey: 'مختارات',
          imageUrl: '',
          placements: [BannerPlacements.homeSections],
        );

        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              homeContentProvider.overrideWith(
                () => _StubHomeNotifier(
                  const HomeContentState(
                    banners: [singleSectionBanner],
                    hasLoaded: true,
                  ),
                ),
              ),
            ],
            child: const MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(child: HomeInlineBannersSection()),
              ),
            ),
          ),
        );

        final inkWellSize = tester.getSize(find.byType(InkWell).first);
        expect(inkWellSize.width, lessThanOrEqualTo(680));
        expect(inkWellSize.height, 224);
        expect(tester.takeException(), isNull);

        const multiSectionBanners = [
          singleSectionBanner,
          HomeBannerItem(
            id: '11',
            titleKey: 'عروض العطور',
            subtitleKey: 'خصومات حصرية لفترة محدودة',
            badgeKey: 'جديد',
            imageUrl: '',
            placements: [BannerPlacements.homeSections],
          ),
        ];

        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              homeContentProvider.overrideWith(
                () => _StubHomeNotifier(
                  const HomeContentState(
                    banners: multiSectionBanners,
                    hasLoaded: true,
                  ),
                ),
              ),
            ],
            child: const MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(child: HomeInlineBannersSection()),
              ),
            ),
          ),
        );

        final pageView = tester.widget<PageView>(find.byType(PageView));
        expect(pageView.controller?.viewportFraction, closeTo(0.38, 0.01));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'HomeCollectionsSection constrains card width on tablet for single and multiple collections',
      (tester) async {
        tester.view.physicalSize = const Size(1024, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        const singleCollection = [
          ProductCollectionItem(
            id: 1,
            title: 'تشكيلة السهرة',
            slug: 'evening-collection',
            promotionalText: 'تصاميم راقية للمناسبات',
            productsCount: 12,
          ),
        ];

        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              homeContentProvider.overrideWith(
                () => _StubHomeNotifier(
                  const HomeContentState(
                    collections: singleCollection,
                    hasLoaded: true,
                  ),
                ),
              ),
            ],
            child: const MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  child: SizedBox(width: 1024, child: HomeCollectionsSection()),
                ),
              ),
            ),
          ),
        );

        final cardSize = tester.getSize(find.byType(ClipRRect).first);
        expect(cardSize.width, lessThanOrEqualTo(420));
        expect(cardSize.height, inInclusiveRange(256, 316));
        expect(tester.takeException(), isNull);

        const multiCollections = [
          ProductCollectionItem(
            id: 1,
            title: 'تشكيلة 1',
            slug: 'c1',
            productsCount: 8,
          ),
          ProductCollectionItem(
            id: 2,
            title: 'تشكيلة 2',
            slug: 'c2',
            productsCount: 10,
          ),
          ProductCollectionItem(
            id: 3,
            title: 'تشكيلة 3',
            slug: 'c3',
            productsCount: 6,
          ),
        ];

        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              homeContentProvider.overrideWith(
                () => _StubHomeNotifier(
                  const HomeContentState(
                    collections: multiCollections,
                    hasLoaded: true,
                  ),
                ),
              ),
            ],
            child: const MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  child: SizedBox(width: 1024, child: HomeCollectionsSection()),
                ),
              ),
            ),
          ),
        );

        final pageView = tester.widget<PageView>(find.byType(PageView));
        expect(pageView.padEnds, isFalse);
        expect(pageView.controller?.viewportFraction, closeTo(0.34, 0.01));
        expect(tester.takeException(), isNull);
      },
    );
  });
}

class _StubHomeNotifier extends HomeContentNotifier {
  final HomeContentState _initial;
  _StubHomeNotifier(this._initial);

  @override
  HomeContentState build() => _initial;
}

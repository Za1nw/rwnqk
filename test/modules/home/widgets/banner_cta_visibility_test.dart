import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/listing_banners_slider.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_banner_item.dart';
import 'package:rwnaqk_frontend/modules/home/providers/home_providers.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/banner_carousel.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/home_inline_banners_section.dart';

class _FakeHomeContentNotifier extends HomeContentNotifier {
  _FakeHomeContentNotifier(this._banners);
  final List<HomeBannerItem> _banners;

  @override
  HomeContentState build() {
    return HomeContentState(
      bannerPlacements: {
        BannerPlacements.homeSections: _banners,
      },
    );
  }
}

void main() {
  const infoOnlyBanner = HomeBannerItem(
    id: 'b1',
    titleKey: 'خبر جديد',
    subtitleKey: 'إعلان بدون رابط',
    badgeKey: 'جديد',
    imageUrl: '',
    linkType: 'none',
    linkValue: null,
  );

  const emptyCategoryBanner = HomeBannerItem(
    id: 'b2',
    titleKey: 'بانر فئة فارغة',
    subtitleKey: '',
    badgeKey: '',
    imageUrl: '',
    linkType: 'category',
    linkValue: '   ',
  );

  const linkedCategoryBanner = HomeBannerItem(
    id: 'b3',
    titleKey: 'عروض الصيف',
    subtitleKey: 'خصومات مميزة',
    badgeKey: 'خصم',
    imageUrl: '',
    linkType: 'category',
    linkValue: '10',
  );

  test('HomeBannerItem.hasAction matches navigable links only', () {
    expect(infoOnlyBanner.hasAction, isFalse);
    expect(emptyCategoryBanner.hasAction, isFalse);
    expect(linkedCategoryBanner.hasAction, isTrue);
    expect(
      const HomeBannerItem(
        id: 'b4',
        titleKey: '',
        subtitleKey: '',
        badgeKey: '',
        imageUrl: '',
        linkType: 'product',
        linkValue: '42',
      ).hasAction,
      isTrue,
    );
  });

  testWidgets('BannerCarousel hides "تسوق الآن" when banner has no action', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: BannerCarousel(
              items: const [infoOnlyBanner],
              index: 0,
              onChanged: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('تسوق الآن'), findsNothing);

    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: BannerCarousel(
              items: const [linkedCategoryBanner],
              index: 0,
              onChanged: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('تسوق الآن'), findsOneWidget);
  });

  testWidgets('HomeInlineBannersSection hides "اكتشف" when banner has no action', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          homeContentProvider.overrideWith(
            () => _FakeHomeContentNotifier(const [infoOnlyBanner]),
          ),
        ],
        child: const MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(body: HomeInlineBannersSection(showHeader: false)),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('اكتشف'), findsNothing);

    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          homeContentProvider.overrideWith(
            () => _FakeHomeContentNotifier(const [linkedCategoryBanner]),
          ),
        ],
        child: const MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(body: HomeInlineBannersSection(showHeader: false)),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('اكتشف'), findsOneWidget);
  });

  testWidgets('ListingBannersSlider hides "تسوق الآن" when banner has no action', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: ListingBannersSlider(
              banners: [infoOnlyBanner],
              enableAutoPlay: false,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('تسوق الآن'), findsNothing);

    await tester.pumpWidget(
      const MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: ListingBannersSlider(
              banners: [linkedCategoryBanner],
              enableAutoPlay: false,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('تسوق الآن'), findsOneWidget);
  });
}

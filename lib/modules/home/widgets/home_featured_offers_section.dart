import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/widgets/common/app_section_header.dart';
import 'package:rwnaqk_frontend/modules/checkout/widgets/product_horizontal_list.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_banner_item.dart';
import 'package:rwnaqk_frontend/modules/home/providers/home_providers.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/banner_navigation.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/home_inline_banners_section.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/home_layout.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/home_skeletons.dart';

/// قسم «عروض مميزة» المدمج في الشاشة الرئيسية:
/// يجمع التخفيضات السريعة والمنتجات المخفضة والعروض الترويجية المتاحة في مكان واحد
/// دون تكرار للمنتجات، ويختفي تلقائياً إذا لم تتوفر عروض مؤهلة.
class HomeFeaturedOffersSection extends ConsumerWidget {
  final double itemWidth;
  final double height;

  const HomeFeaturedOffersSection({
    super.key,
    required this.itemWidth,
    required this.height,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final offers = ref.watch(
      homeContentProvider.select((s) => s.featuredOffers),
    );
    final rawBanners = ref.watch(
      homeContentProvider.select(
        (s) => s.bannersFor(BannerPlacements.homeSections),
      ),
    );
    final promoBanners = filterValidBanners(rawBanners);
    final isLoading = ref.watch(
      homeContentProvider.select(
        (s) => s.isSectionLoading(HomeSection.flashSale),
      ),
    );
    final notifier = ref.read(homeContentProvider.notifier);

    if (offers.isEmpty && promoBanners.isEmpty && !isLoading) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppSectionHeader(
          title: 'عروض مميزة',
          actionText: offers.isNotEmpty ? Tk.homeSeeAll.tr : null,
          onActionTap: offers.isNotEmpty ? notifier.openFlashSaleScreen : null,
        ),
        const SizedBox(height: HomeLayout.innerGap),
        if (isLoading && offers.isEmpty)
          HomeProductHorizontalListSkeleton(
            itemWidth: itemWidth,
            height: height,
          )
        else if (offers.isNotEmpty)
          ProductHorizontalList(
            items: offers,
            itemWidth: itemWidth,
            height: height,
            onTap: notifier.openProduct,
          ),
        if (promoBanners.isNotEmpty) ...[
          if (offers.isNotEmpty) const SizedBox(height: 14),
          const HomeInlineBannersSection(showHeader: false),
        ],
      ],
    );
  }
}

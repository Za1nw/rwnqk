import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/routing/app_nav.dart';
import 'package:rwnaqk_frontend/core/services/firebase/firebase_providers.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/utils/app_breakpoints.dart';
import 'package:rwnaqk_frontend/core/widgets/common/operational_banner_card.dart';
import 'package:rwnaqk_frontend/modules/checkout/widgets/product_card.dart';
import 'package:rwnaqk_frontend/modules/customer/providers/addresses_providers.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_banner_item.dart';
import 'package:rwnaqk_frontend/modules/home/providers/home_providers.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/home_banner_section.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/home_categories_section.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/home_collections_section.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/home_discover_section.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/home_featured_offers_section.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/home_layout.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/shop_top_bar.dart';
import 'package:rwnaqk_frontend/modules/notifications/providers/notifications_providers.dart';
import 'package:rwnaqk_frontend/modules/search/providers/search_providers.dart';
import 'package:rwnaqk_frontend/modules/wishlist/providers/wishlist_providers.dart';
import 'package:rwnaqk_frontend/routes/app_routes.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(homeContentProvider.notifier);
    final wishlistCount = ref.watch(
      wishlistProvider.select((s) => s.itemCount),
    );
    final hasFeaturedOffers = ref.watch(
      homeContentProvider.select(
        (s) => s.hasFeaturedOffers || s.isSectionLoading(HomeSection.flashSale),
      ),
    );
    final hasTopBanners = ref.watch(
      homeContentProvider.select(
        (s) =>
            s.bannersFor(BannerPlacements.homeTop).isNotEmpty ||
            s.isSectionLoading(HomeSection.banners),
      ),
    );
    final hasCollections = ref.watch(
      homeContentProvider.select((s) => s.collections.isNotEmpty),
    );
    final sectionVisibility = ref.watch(
      remoteConfigProvider.select((c) => c.homeSectionsVisibility),
    );

    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);

    return Scaffold(
      backgroundColor: context.background,
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, c) {
            final w = c.maxWidth;
            final hPadding = HomeLayout.horizontalPadding(w);
            final contentW = (w - (hPadding * 2)).clamp(
              0.0,
              HomeLayout.maxContentWidth,
            );

            // Sized so 2 full cards + a clear peek of the next card appear on mobile
            final productW = AppBreakpoints.isCompact(contentW)
                ? (contentW * 0.435).clamp(146.0, 164.0)
                : (AppBreakpoints.isLarge(contentW) ? 184.0 : 172.0);
            final horizontalListH = ProductCard.preferredHeightForWidth(
              productW,
              textScale: textScale,
            );

            final justCols = AppBreakpoints.productGridColumns(contentW);

            return RefreshIndicator(
              color: context.primary,
              backgroundColor: context.card,
              onRefresh: () async {
                await notifier.refreshHome();
              },
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                // Bottom padding ensures floating bottom nav bar never obscures last items
                padding: EdgeInsets.fromLTRB(
                  hPadding,
                  8,
                  hPadding,
                  108 + bottomInset,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: HomeLayout.maxContentWidth,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // 1. Modern Compact Home Header & Neutral Search Bar
                        ShopTopBar(
                          title: Tk.homeTitle.tr,
                          searchHint: Tk.homeSearchProductsHint.tr,
                          controller: notifier.searchController,
                          onTapField: () {
                            ref
                                .read(productSearchProvider.notifier)
                                .clearQuery();
                            AppNav.toNamed(AppRoutes.search);
                          },
                          showBrandHeader: true,
                          locationText: () {
                            final activeAddress =
                                ref.watch(selectedAddressProvider) ??
                                ref.watch(defaultAddressProvider);
                            if (activeAddress == null ||
                                activeAddress.isEmpty) {
                              return Tk.homeSelectDeliveryAddress.tr;
                            }
                            final addressSummary =
                                activeAddress.address.trim().isNotEmpty
                                ? activeAddress.address.trim()
                                : activeAddress.formatted.trim();
                            return Tk.homeDeliverTo.trParams({
                              'address': addressSummary,
                            });
                          }(),
                          onLocationTap: () =>
                              AppNav.toNamed(AppRoutes.addresses),
                          onNotifications: () =>
                              AppNav.toNamed(AppRoutes.notifications),
                          unreadNotificationsCount:
                              ref
                                  .watch(notificationsProvider)
                                  .asData
                                  ?.value
                                  .unreadCount ??
                              0,
                          onWishlist: () => AppNav.toNamed(AppRoutes.wishlist),
                          wishlistCount: wishlistCount,
                        ),

                        const OperationalBannerCard(
                          placement: 'home',
                          margin: EdgeInsets.only(top: 12),
                        ),

                        if (hasTopBanners && sectionVisibility.banners) ...[
                          const SizedBox(height: 16),
                          // 2. Hero Carousel
                          const HomeBannerSection(),
                        ],

                        if (sectionVisibility.categories) ...[
                          const SizedBox(height: HomeLayout.sectionGap),
                          // 3. Categories
                          const HomeCategoriesSection(),
                        ],

                        if (hasCollections &&
                            sectionVisibility.collections) ...[
                          const SizedBox(height: HomeLayout.sectionGap),
                          // 4. Rwnaqk Collections
                          const HomeCollectionsSection(),
                        ],

                        if (hasFeaturedOffers &&
                            sectionVisibility.featuredOffers) ...[
                          const SizedBox(height: HomeLayout.sectionGap),
                          // 5. Featured Offers
                          HomeFeaturedOffersSection(
                            itemWidth: productW,
                            height: horizontalListH,
                          ),
                        ],

                        if (sectionVisibility.discover) ...[
                          const SizedBox(height: HomeLayout.sectionGap),
                          // 6. Product Discovery
                          HomeDiscoverSection(crossAxisCount: justCols),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

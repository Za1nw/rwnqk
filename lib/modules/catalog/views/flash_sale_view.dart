import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/routing/app_nav.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/utils/app_breakpoints.dart';
import 'package:rwnaqk_frontend/core/widgets/common/app_action_icon_button.dart';
import 'package:rwnaqk_frontend/core/widgets/common/app_empty_state.dart';
import 'package:rwnaqk_frontend/core/widgets/common/app_error_state.dart';
import 'package:rwnaqk_frontend/modules/cart/providers/cart_providers.dart';
import 'package:rwnaqk_frontend/modules/catalog/providers/catalog_providers.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/active_filters_strip.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/flash_sale_campaign_banner.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/listing_controls_bar.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/listing_sort_sheet.dart';
import 'package:rwnaqk_frontend/modules/checkout/widgets/product_grid_section.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_banner_item.dart';
import 'package:rwnaqk_frontend/modules/home/providers/home_providers.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/banner_navigation.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/home_layout.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/home_skeletons.dart';
import 'package:rwnaqk_frontend/routes/app_routes.dart';

/// شاشة التخفيضات السريعة بتصميم موحّد مع شاشة المنتجات وإعلان مدمج وأدوات ترتيب وتصفية مستقلة
class FlashSaleScreen extends ConsumerWidget {
  const FlashSaleScreen({super.key});

  Future<void> _openSort(
    BuildContext context,
    FlashSaleState state,
    FlashSaleNotifier notifier,
  ) async {
    final selected = await ListingSortSheet.show(context, current: state.sort);
    if (selected != null) {
      notifier.setSort(selected);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(flashSaleProvider);
    final notifier = ref.read(flashSaleProvider.notifier);
    final cartCount = ref.watch(cartProvider.select((s) => s.itemCount));
    final rawFlashBanners = ref.watch(
      homeContentProvider.select(
        (s) => s.bannersFor(BannerPlacements.flashSaleScreen),
      ),
    );
    final flashBanners = filterValidBanners(rawFlashBanners);

    return Scaffold(
      backgroundColor: context.background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, c) {
            final w = c.maxWidth;
            final cols = AppBreakpoints.productGridColumns(w);
            final items = state.products;

            return Column(
              children: [
                // 1. شريط التنقل العلوي المتناسق (رجوع + عنوان + بحث + سلة)
                _FlashSaleTopBar(
                  cartCount: cartCount,
                  onBack: () => Navigator.of(context).maybePop(),
                  onSearch: () => AppNav.toNamed(AppRoutes.search),
                  onCart: () => AppNav.toNamed(AppRoutes.cart),
                ),

                // 2. محتوى الصفحة القابل للتمرير والتحديث
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: () => notifier.refresh(forceRefresh: true),
                    color: context.primary,
                    backgroundColor: context.card,
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(
                        parent: BouncingScrollPhysics(),
                      ),
                      padding: const EdgeInsetsDirectional.fromSTEB(
                        16,
                        8,
                        16,
                        24,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // القسم الإعلاني الخاص بالعروض (تصميم حملة ترويجية خاص بـ flash_sale_screen)
                          if (flashBanners.isNotEmpty) ...[
                            FlashSaleCampaignBanner(banners: flashBanners),
                            const SizedBox(height: 14),
                          ],

                          // شريط اختيار نسب الخصم
                          _FlashSaleDiscountSelector(
                            discounts: state.discounts,
                            selected: state.selectedDiscount,
                            onChanged: notifier.selectDiscount,
                          ),

                          const SizedBox(height: 8),

                          // شريط التحكم الموحد (عدد العروض + ترتيب مستقل + تصفية مستقلة)
                          ListingControlsBar(
                            count: items.length,
                            isLoading: state.isLoading && items.isEmpty,
                            sort: state.sort,
                            filterCount: state.activeFiltersCount,
                            onSortTap: () => _openSort(context, state, notifier),
                            onFilterTap: () => notifier.openFilters(context),
                          ),

                          if (state.filterResult != null &&
                              state.activeFiltersCount > 0)
                            ActiveFiltersStrip(
                              filter: state.filterResult!,
                              facets: state.facets,
                              resultsCount: state.isLoading
                                  ? null
                                  : items.length,
                              onUpdateFilter: notifier.setFilter,
                              onClearAll: notifier.clearFilters,
                              onOpenFilterSheet: () =>
                                  notifier.openFilters(context),
                              padding: const EdgeInsets.only(top: 6, bottom: 4),
                            ),

                          const SizedBox(height: 12),

                          // عرض المنتجات أو حالة التحميل / الخطأ / الفراغ
                          if (state.isLoading && items.isEmpty)
                            HomeProductGridSkeleton(crossAxisCount: cols)
                          else if (state.errorMessage != null && items.isEmpty)
                            AppErrorState(
                              title: state.errorMessage!,
                              subtitle: Tk.commonPleaseTryAgain.tr,
                              buttonText: Tk.commonRetry.tr,
                              onRetry: () =>
                                  notifier.refresh(forceRefresh: true),
                              expanded: false,
                            )
                          else if (items.isEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  AppEmptyState(
                                    title: Tk.flashSaleNoOffersTitle.tr,
                                    subtitle: Tk.flashSaleNoOffersSubtitle.tr,
                                    icon: Icons.local_offer_outlined,
                                  ),
                                  if (state.selectedDiscount > 0 ||
                                      state.activeFiltersCount > 0) ...[
                                    const SizedBox(height: 14),
                                    TextButton.icon(
                                      onPressed: () {
                                        if (state.selectedDiscount > 0) {
                                          notifier.selectDiscount(0);
                                        }
                                        if (state.activeFiltersCount > 0) {
                                          notifier.clearFilters();
                                        }
                                      },
                                      icon: const Icon(
                                        Icons.restart_alt_rounded,
                                        size: 18,
                                      ),
                                      label: Text(
                                        Tk.flashSaleAllDiscount.tr,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            )
                          else
                            ProductGridSection(
                              items: items,
                              crossAxisCount: cols,
                              crossAxisSpacing: HomeLayout.gridSpacing,
                              mainAxisSpacing: HomeLayout.gridSpacing,
                              childAspectRatio: 0.84,
                              onTap: notifier.openProduct,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// شريط التنقل العلوي بتصميم موحد وأنيق
class _FlashSaleTopBar extends StatelessWidget {
  final int cartCount;
  final VoidCallback onBack;
  final VoidCallback onSearch;
  final VoidCallback onCart;

  const _FlashSaleTopBar({
    this.cartCount = 0,
    required this.onBack,
    required this.onSearch,
    required this.onCart,
  });

  @override
  Widget build(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 10),
      decoration: BoxDecoration(
        color: context.background,
        border: Border(
          bottom: BorderSide(
            color: context.border.withValues(alpha: 0.35),
            width: 1,
          ),
        ),
      ),
      child: Row(
        children: [
          AppActionIconButton(
            icon: isRtl
                ? Icons.arrow_forward_rounded
                : Icons.arrow_back_rounded,
            onTap: onBack,
            backgroundColor: context.card,
            iconColor: context.foreground,
            borderColor: context.border.withValues(alpha: 0.55),
            size: 40,
            radius: 12,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              Tk.flashSaleTitle.tr,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: context.foreground,
                fontSize: 18,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          AppActionIconButton(
            icon: Icons.search_rounded,
            onTap: onSearch,
            size: 38,
            iconSize: 19,
            backgroundColor: context.card,
            borderColor: context.border.withValues(alpha: 0.7),
            iconColor: context.foreground,
          ),
          const SizedBox(width: 8),
          Stack(
            clipBehavior: Clip.none,
            children: [
              AppActionIconButton(
                icon: Icons.shopping_bag_outlined,
                onTap: onCart,
                size: 38,
                iconSize: 19,
                backgroundColor: context.card,
                borderColor: context.border.withValues(alpha: 0.7),
                iconColor: context.foreground,
              ),
              if (cartCount > 0)
                PositionedDirectional(
                  top: -2,
                  end: -2,
                  child: Container(
                    constraints: const BoxConstraints(
                      minWidth: 16,
                      minHeight: 16,
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(
                      color: context.primary,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      cartCount > 99 ? '99+' : '$cartCount',
                      style: TextStyle(
                        color: context.primaryForeground,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w900,
                        height: 1.1,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// شريط فلاتر نسب الخصم بنمط رقائق أفقية سهلة الاستخدام
class _FlashSaleDiscountSelector extends StatelessWidget {
  final List<int> discounts;
  final int selected;
  final ValueChanged<int> onChanged;

  const _FlashSaleDiscountSelector({
    required this.discounts,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.tune_rounded, size: 16, color: context.primary),
            const SizedBox(width: 6),
            Text(
              Tk.flashSaleSubtitle.tr,
              style: TextStyle(
                color: context.foreground,
                fontSize: 14,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 42,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: discounts.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, i) {
              final d = discounts[i];
              final isSelected = d == selected;
              final label = d == 0 ? Tk.flashSaleAllDiscount.tr : 'خصم $d%+';

              return Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => onChanged(d),
                  borderRadius: BorderRadius.circular(12),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOutCubic,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: isSelected ? context.primary : context.card,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isSelected
                            ? context.primary
                            : context.border,
                        width: isSelected ? 1.5 : 1.0,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isSelected) ...[
                          Icon(
                            Icons.check_rounded,
                            size: 14,
                            color: context.primaryForeground,
                          ),
                          const SizedBox(width: 5),
                        ],
                        Text(
                          label,
                          style: TextStyle(
                            color: isSelected
                                ? context.primaryForeground
                                : context.foreground.withValues(alpha: 0.85),
                            fontWeight: isSelected
                                ? FontWeight.w900
                                : FontWeight.w700,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

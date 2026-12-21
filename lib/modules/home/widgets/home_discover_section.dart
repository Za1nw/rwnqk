import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/widgets/common/app_section_header.dart';
import 'package:rwnaqk_frontend/modules/checkout/widgets/product_grid_section.dart';
import 'package:rwnaqk_frontend/modules/home/providers/home_providers.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/home_layout.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/home_skeletons.dart';

/// قسم «اكتشف منتجاتنا» بتبويبات منظمة بدلاً من تكرار أقسام متتالية:
/// - الأكثر شعبية
/// - وصل حديثاً
/// - اختيرت لك (يظهر فقط عند توفر توصيات شخصية حقيقية مستقلة)
class HomeDiscoverSection extends ConsumerWidget {
  static const int maxHomeItems = 8;

  final int crossAxisCount;

  const HomeDiscoverSection({super.key, required this.crossAxisCount});

  String _tabLabel(HomeDiscoverTab tab) {
    switch (tab) {
      case HomeDiscoverTab.mostPopular:
        return Tk.homeMostPopular.tr;
      case HomeDiscoverTab.newItems:
        return Tk.homeNewItems.tr;
      case HomeDiscoverTab.justForYou:
        return 'اختيرت لك';
    }
  }

  HomeSection _sectionForTab(HomeDiscoverTab tab) {
    switch (tab) {
      case HomeDiscoverTab.mostPopular:
        return HomeSection.mostPopular;
      case HomeDiscoverTab.newItems:
        return HomeSection.newItems;
      case HomeDiscoverTab.justForYou:
        return HomeSection.justForYou;
    }
  }

  VoidCallback _seeAllForTab(
    HomeContentNotifier notifier,
    HomeDiscoverTab tab,
  ) {
    switch (tab) {
      case HomeDiscoverTab.mostPopular:
        return notifier.onSeeAllMostPopular;
      case HomeDiscoverTab.newItems:
        return notifier.onSeeAllNewItems;
      case HomeDiscoverTab.justForYou:
        return notifier.onSeeAllJustForYou;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tabs = ref.watch(
      homeContentProvider.select((s) => s.availableDiscoverTabs),
    );
    final activeTab = ref.watch(
      homeContentProvider.select((s) => s.effectiveDiscoverTab),
    );
    final items = ref.watch(
      homeContentProvider.select((s) => s.discoverProductsFor(activeTab)),
    );
    final isLoading = ref.watch(
      homeContentProvider.select(
        (s) => s.isSectionLoading(_sectionForTab(activeTab)),
      ),
    );
    final hasLoaded = ref.watch(
      homeContentProvider.select((s) => s.hasLoaded),
    );
    final notifier = ref.read(homeContentProvider.notifier);

    if (hasLoaded && tabs.isEmpty && !isLoading) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const AppSectionHeader(title: 'اكتشف منتجاتنا'),
          const SizedBox(height: HomeLayout.innerGap),
          HomeSectionEmptyWidget(
            message: 'لا توجد منتجات متاحة للعرض حالياً',
            icon: Icons.storefront_outlined,
            height: 125,
            onRetry: () => notifier.refreshHome(),
          ),
        ],
      );
    }

    final visibleItems = items.length > maxHomeItems
        ? items.take(maxHomeItems).toList()
        : items;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppSectionHeader(
          title: 'اكتشف منتجاتنا',
          actionText: visibleItems.isNotEmpty ? Tk.homeSeeAll.tr : null,
          onActionTap: visibleItems.isNotEmpty
              ? _seeAllForTab(notifier, activeTab)
              : null,
        ),
        if (tabs.length > 1) ...[
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: [
                for (int i = 0; i < tabs.length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  _DiscoverTabChip(
                    label: _tabLabel(tabs[i]),
                    selected: tabs[i] == activeTab,
                    onTap: () => notifier.selectDiscoverTab(tabs[i]),
                  ),
                ],
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        if (isLoading && visibleItems.isEmpty)
          HomeProductGridSkeleton(crossAxisCount: crossAxisCount)
        else if (visibleItems.isNotEmpty)
          ProductGridSection(
            items: visibleItems,
            crossAxisCount: crossAxisCount,
            crossAxisSpacing: HomeLayout.gridSpacing,
            mainAxisSpacing: HomeLayout.gridSpacing,
            onTap: notifier.openProduct,
            childAspectRatio: 1.0,
          )
        else
          HomeSectionEmptyWidget(
            message: 'لا توجد منتجات في هذا القسم حالياً',
            icon: Icons.inventory_2_outlined,
            height: 125,
            onRetry: () => notifier.retrySection(_sectionForTab(activeTab)),
          ),
      ],
    );
  }
}

class _DiscoverTabChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _DiscoverTabChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          decoration: BoxDecoration(
            gradient: selected ? BrandGradients.royalBurgundy : null,
            color: selected ? null : context.card,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected
                  ? BrandColors.gold.withValues(alpha: 0.55)
                  : context.border.withValues(alpha: isDark ? 0.45 : 0.7),
              width: 1.0,
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: BrandColors.burgundy.withValues(alpha: 0.22),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : null,
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? Colors.white : context.foreground,
              fontSize: 13,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
              fontFamily: 'Cairo',
            ),
          ),
        ),
      ),
    );
  }
}

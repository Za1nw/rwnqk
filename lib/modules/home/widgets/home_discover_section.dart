import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/widgets/common/app_section_header.dart';
import 'package:rwnaqk_frontend/modules/checkout/widgets/product_grid_section.dart';
import 'package:rwnaqk_frontend/modules/home/providers/home_providers.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/home_layout.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/home_skeletons.dart';

/// قسم «اكتشف منتجاتنا» بتبويبات Segmented Control عصرية وشبكة منتجات متناسقة:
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
    final hasLoaded = ref.watch(homeContentProvider.select((s) => s.hasLoaded));
    final notifier = ref.read(homeContentProvider.notifier);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    if (hasLoaded && tabs.isEmpty && !isLoading) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const AppSectionHeader(title: 'اكتشف منتجاتنا'),
          const SizedBox(height: HomeLayout.innerGap),
          HomeSectionEmptyWidget(
            message: 'لا توجد منتجات متاحة للعرض حالياً',
            icon: Icons.storefront_outlined,
            height: 120,
            onRetry: () => notifier.refreshHome(),
          ),
        ],
      );
    }

    final visibleItems = items.length > maxHomeItems
        ? items.take(maxHomeItems).toList()
        : items;

    final Widget contentBody;
    if (isLoading && visibleItems.isEmpty) {
      contentBody = HomeProductGridSkeleton(
        key: ValueKey<String>('skeleton_${activeTab.name}'),
        crossAxisCount: crossAxisCount,
      );
    } else if (visibleItems.isNotEmpty) {
      contentBody = ProductGridSection(
        key: ValueKey<String>('grid_${activeTab.name}'),
        items: visibleItems,
        crossAxisCount: crossAxisCount,
        crossAxisSpacing: HomeLayout.gridSpacing,
        mainAxisSpacing: HomeLayout.gridSpacing,
        onTap: notifier.openProduct,
        childAspectRatio: 1.0,
      );
    } else {
      contentBody = HomeSectionEmptyWidget(
        key: ValueKey<String>('empty_${activeTab.name}'),
        message: 'لا توجد منتجات في هذا القسم حالياً',
        icon: Icons.inventory_2_outlined,
        height: 120,
        onRetry: () => notifier.retrySection(_sectionForTab(activeTab)),
      );
    }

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
          _DiscoverSegmentedBar(
            tabs: tabs,
            activeTab: activeTab,
            labelBuilder: _tabLabel,
            onSelect: (tab) {
              if (tab != activeTab) {
                HapticFeedback.selectionClick();
                notifier.selectDiscoverTab(tab);
              }
            },
          ),
        ],
        const SizedBox(height: 14),
        AnimatedSwitcher(
          duration: reduceMotion
              ? Duration.zero
              : const Duration(milliseconds: 180),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          child: contentBody,
        ),
      ],
    );
  }
}

class _DiscoverSegmentedBar extends StatelessWidget {
  final List<HomeDiscoverTab> tabs;
  final HomeDiscoverTab activeTab;
  final String Function(HomeDiscoverTab) labelBuilder;
  final ValueChanged<HomeDiscoverTab> onSelect;

  const _DiscoverSegmentedBar({
    required this.tabs,
    required this.activeTab,
    required this.labelBuilder,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final trackColor = Color.lerp(
      context.background,
      context.foreground,
      isDark ? 0.08 : 0.045,
    )!;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Container(
        padding: const EdgeInsets.all(3.5),
        decoration: BoxDecoration(
          color: trackColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: context.border.withValues(alpha: isDark ? 0.45 : 0.35),
            width: 0.8,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (int i = 0; i < tabs.length; i++) ...[
              if (i > 0) const SizedBox(width: 4),
              _DiscoverSegmentItem(
                label: labelBuilder(tabs[i]),
                selected: tabs[i] == activeTab,
                onTap: () => onSelect(tabs[i]),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DiscoverSegmentItem extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _DiscoverSegmentItem({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(9.5),
          child: AnimatedContainer(
            duration: reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            constraints: const BoxConstraints(minHeight: 38, minWidth: 104),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? context.primary : Colors.transparent,
              borderRadius: BorderRadius.circular(9.5),
            ),
            child: Text(
              label,
              style: TextStyle(
                color: selected
                    ? context.primaryForeground
                    : context.mutedForeground,
                fontSize: 13,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                fontFamily: 'Cairo',
                height: 1.2,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

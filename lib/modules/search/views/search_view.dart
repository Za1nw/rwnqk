import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/utils/app_breakpoints.dart';
import 'package:rwnaqk_frontend/core/widgets/common/app_section_header.dart';
import 'package:rwnaqk_frontend/modules/checkout/widgets/product_card.dart';
import 'package:rwnaqk_frontend/modules/checkout/widgets/product_grid_section.dart';
import 'package:rwnaqk_frontend/modules/checkout/widgets/product_horizontal_list.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/shop_top_bar.dart';
import 'package:rwnaqk_frontend/modules/search/models/search_suggestion_item.dart';
import 'package:rwnaqk_frontend/modules/search/providers/search_providers.dart';
import 'package:rwnaqk_frontend/modules/search/widgets/search_chip_group.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  late final TextEditingController _searchC;

  @override
  void initState() {
    super.initState();
    _searchC = TextEditingController(
      text: ref.read(productSearchProvider).query,
    );
  }

  @override
  void dispose() {
    _searchC.dispose();
    super.dispose();
  }

  void _selectQuery(String value, {String source = 'live_suggestion'}) {
    _searchC.text = value;
    _searchC.selection = TextSelection.fromPosition(
      TextPosition(offset: value.length),
    );
    ref.read(productSearchProvider.notifier).onTapChip(value, source: source);
  }

  void _selectSuggestion(SearchSuggestionItem item) {
    if (item.type == SearchSuggestionType.tag || !item.isStructured) {
      _searchC.text = item.name;
      _searchC.selection = TextSelection.fromPosition(
        TextPosition(offset: item.name.length),
      );
    }
    ref.read(productSearchProvider.notifier).onSelectSuggestionItem(item);
  }

  @override
  Widget build(BuildContext context) {
    final searchState = ref.watch(productSearchProvider);
    final suggestions = ref.watch(structuredSearchSuggestionsProvider);
    final notifier = ref.read(productSearchProvider.notifier);
    final trimmedQuery = searchState.query.trim();

    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) {
          notifier.clearQuery();
        }
      },
      child: Scaffold(
        backgroundColor: context.background,
        body: SafeArea(
          child: Column(
            children: [
              // Pinned clean search header
              Container(
                padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 16, 12),
                decoration: BoxDecoration(
                  color: context.background,
                  border: Border(
                    bottom: BorderSide(
                      color: context.border.withValues(alpha: 0.6),
                    ),
                  ),
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1120),
                    child: ShopTopBar(
                      title: Tk.searchTitle.tr,
                      searchHint: Tk.searchHint.tr,
                      controller: _searchC,
                      onChanged: notifier.onQueryChanged,
                      onSubmitted: notifier.submitSearch,
                      padding: EdgeInsets.zero,
                    ),
                  ),
                ),
              ),

              // Scrollable body: live suggestions when typing, or editorial search home
              Expanded(
                child: trimmedQuery.isNotEmpty
                    ? _LiveSuggestionsView(
                        query: trimmedQuery,
                        suggestions: suggestions,
                        onSubmitQuery: () =>
                            notifier.submitSearch(trimmedQuery),
                        onSelectSuggestion: _selectSuggestion,
                        onFillSuggestion: (value) {
                          _searchC.text = value;
                          _searchC.selection = TextSelection.fromPosition(
                            TextPosition(offset: value.length),
                          );
                          notifier.onQueryChanged(value);
                        },
                      )
                    : LayoutBuilder(
                        builder: (context, constraints) {
                          final maxW = constraints.maxWidth;
                          final isWide = maxW >= 760;
                          final padH = maxW >= 900
                              ? 28.0
                              : maxW >= 600
                              ? 22.0
                              : 16.0;

                          final historyCard = searchState.history.isNotEmpty
                              ? _SearchSectionCard(
                                  title: Tk.searchHistory.tr,
                                  icon: Icons.history_rounded,
                                  trailing: TextButton(
                                    onPressed: notifier.clearHistory,
                                    style: TextButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      minimumSize: const Size(0, 32),
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                    ),
                                    child: Text(
                                      Tk.searchClearAll.tr,
                                      style: TextStyle(
                                        color: context.primary,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12.5,
                                      ),
                                    ),
                                  ),
                                  child: SearchChipGroup(
                                    items: searchState.history,
                                    variant: SearchChipVariant.history,
                                    onTap: (v) =>
                                        _selectQuery(v, source: 'history'),
                                    onRemove: notifier.removeHistoryItem,
                                  ),
                                )
                              : null;

                          final recommendationsCard =
                              searchState.recommendations.isNotEmpty
                              ? _SearchSectionCard(
                                  title: Tk.searchRecommendations.tr,
                                  icon: Icons.trending_up_rounded,
                                  iconColor: context.primary,
                                  child: SearchChipGroup(
                                    items: searchState.recommendations,
                                    variant: SearchChipVariant.recommendation,
                                    onTap: (v) => _selectQuery(
                                      v,
                                      source: 'recommendation',
                                    ),
                                  ),
                                )
                              : null;

                          final discoverCols = maxW >= 960
                              ? 4
                              : maxW >= 700
                              ? 3
                              : 2;

                          return SingleChildScrollView(
                            physics: const BouncingScrollPhysics(),
                            padding: EdgeInsetsDirectional.fromSTEB(
                              padH,
                              16,
                              padH,
                              24,
                            ),
                            child: Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 1120,
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (isWide &&
                                        historyCard != null &&
                                        recommendationsCard != null) ...[
                                      IntrinsicHeight(
                                        child: Row(
                                          key: const ValueKey(
                                            'search_wide_cards_row',
                                          ),
                                          crossAxisAlignment:
                                              CrossAxisAlignment.stretch,
                                          children: [
                                            Expanded(child: historyCard),
                                            const SizedBox(width: 16),
                                            Expanded(
                                              child: recommendationsCard,
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(height: 22),
                                    ] else ...[
                                      if (historyCard != null) ...[
                                        historyCard,
                                        const SizedBox(height: 16),
                                      ],
                                      if (recommendationsCard != null) ...[
                                        recommendationsCard,
                                        const SizedBox(height: 22),
                                      ],
                                    ],

                                    // Discover Products
                                    if (searchState.discover.isNotEmpty) ...[
                                      AppSectionHeader(
                                        title: Tk.searchDiscover.tr,
                                      ),
                                      const SizedBox(height: 12),
                                      if (isWide)
                                        ProductGridSection(
                                          key: const ValueKey(
                                            'search_wide_discover_grid',
                                          ),
                                          items: searchState.discover,
                                          crossAxisCount: discoverCols,
                                          crossAxisSpacing: 14,
                                          mainAxisSpacing: 14,
                                          childAspectRatio: 0.64,
                                          onTap: notifier.openProduct,
                                        )
                                      else
                                        LayoutBuilder(
                                          builder: (ctx, c) {
                                            final w = c.maxWidth;
                                            final cardW =
                                                AppBreakpoints.isCompact(w)
                                                ? 155.0
                                                : 170.0;
                                            final listH =
                                                ProductCard.preferredHeightForWidth(
                                                  cardW,
                                                  textScale:
                                                      MediaQuery.textScalerOf(
                                                        ctx,
                                                      ).scale(1.0),
                                                );

                                            return ProductHorizontalList(
                                              items: searchState.discover,
                                              itemWidth: cardW,
                                              height: listH,
                                              onTap: notifier.openProduct,
                                            );
                                          },
                                        ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SearchSectionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color? iconColor;
  final Widget? trailing;
  final Widget child;

  const _SearchSectionCard({
    required this.title,
    required this.icon,
    this.iconColor,
    this.trailing,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.border.withValues(alpha: 0.75)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: iconColor ?? context.mutedForeground),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: context.foreground,
                    fontWeight: FontWeight.w800,
                    fontSize: 14.5,
                  ),
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _LiveSuggestionsView extends StatelessWidget {
  final String query;
  final List<SearchSuggestionItem> suggestions;
  final VoidCallback onSubmitQuery;
  final ValueChanged<SearchSuggestionItem> onSelectSuggestion;
  final ValueChanged<String> onFillSuggestion;

  const _LiveSuggestionsView({
    required this.query,
    required this.suggestions,
    required this.onSubmitQuery,
    required this.onSelectSuggestion,
    required this.onFillSuggestion,
  });

  Widget _buildLeading(BuildContext context, SearchSuggestionItem item) {
    final imageUrl = item.imageUrl;
    if (item.type == SearchSuggestionType.product &&
        imageUrl != null &&
        imageUrl.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.network(
          imageUrl,
          width: 34,
          height: 34,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) =>
              _iconBox(context, Icons.inventory_2_outlined),
        ),
      );
    }

    final icon = switch (item.type) {
      SearchSuggestionType.product => Icons.inventory_2_outlined,
      SearchSuggestionType.category => Icons.category_outlined,
      SearchSuggestionType.brand => Icons.verified_outlined,
      SearchSuggestionType.tag => Icons.local_offer_outlined,
      SearchSuggestionType.query => Icons.search_rounded,
    };

    return _iconBox(context, icon);
  }

  Widget _iconBox(BuildContext context, IconData icon) {
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: context.primary.withValues(alpha: context.isDark ? 0.16 : 0.08),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Icon(icon, size: 18, color: context.primary),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 16, 24),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 780),
            child: Column(
              children: [
                Material(
                  color: context.primary.withValues(
                    alpha: context.isDark ? 0.16 : 0.08,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(
                      color: context.primary.withValues(alpha: 0.25),
                    ),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: onSubmitQuery,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 13,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.search_rounded,
                            size: 20,
                            color: context.primary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              Tk.searchForQuery.trParams({'query': query}),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: context.primary,
                                fontWeight: FontWeight.w800,
                                fontSize: 14,
                              ),
                            ),
                          ),
                          Icon(
                            Icons.arrow_forward_ios_rounded,
                            size: 14,
                            color: context.primary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (suggestions.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Container(
                    decoration: BoxDecoration(
                      color: context.card,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: context.border.withValues(alpha: 0.75),
                      ),
                    ),
                    child: Column(
                      children: [
                        for (var i = 0; i < suggestions.length; i++) ...[
                          if (i > 0)
                            Divider(
                              height: 1,
                              color: context.border.withValues(alpha: 0.55),
                            ),
                          InkWell(
                            borderRadius: BorderRadius.vertical(
                              top: i == 0
                                  ? const Radius.circular(16)
                                  : Radius.zero,
                              bottom: i == suggestions.length - 1
                                  ? const Radius.circular(16)
                                  : Radius.zero,
                            ),
                            onTap: () => onSelectSuggestion(suggestions[i]),
                            child: Padding(
                              padding: const EdgeInsetsDirectional.fromSTEB(
                                12,
                                10,
                                8,
                                10,
                              ),
                              child: Row(
                                children: [
                                  _buildLeading(context, suggestions[i]),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      suggestions[i].name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: context.foreground,
                                        fontWeight: FontWeight.w600,
                                        fontSize: 13.5,
                                      ),
                                    ),
                                  ),
                                  if (suggestions[i].type.isStructured) ...[
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: context.primary.withValues(
                                          alpha: context.isDark ? 0.18 : 0.08,
                                        ),
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                      ),
                                      child: Text(
                                        suggestions[i].type.badgeLabel,
                                        style: TextStyle(
                                          color: context.primary,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ),
                                  ],
                                  IconButton(
                                    onPressed: () =>
                                        onFillSuggestion(suggestions[i].name),
                                    visualDensity: VisualDensity.compact,
                                    icon: Icon(
                                      Icons.north_west_rounded,
                                      size: 17,
                                      color: context.mutedForeground,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

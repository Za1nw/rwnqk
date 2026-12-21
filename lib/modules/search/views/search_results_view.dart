import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/utils/app_breakpoints.dart';
import 'package:rwnaqk_frontend/core/widgets/common/app_empty_state.dart';
import 'package:rwnaqk_frontend/core/widgets/common/app_page_loading.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/active_filters_strip.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/app_filter_button.dart';
import 'package:rwnaqk_frontend/modules/checkout/widgets/product_grid_section.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/shop_top_bar.dart';
import 'package:rwnaqk_frontend/modules/search/providers/search_providers.dart';

class SearchResultsScreen extends ConsumerStatefulWidget {
  const SearchResultsScreen({super.key});

  @override
  ConsumerState<SearchResultsScreen> createState() =>
      _SearchResultsScreenState();
}

class _SearchResultsScreenState extends ConsumerState<SearchResultsScreen> {
  late final TextEditingController _searchC;
  late final ScrollController _scrollC;

  @override
  void initState() {
    super.initState();
    _searchC = TextEditingController(
      text: ref.read(productSearchProvider).query,
    );
    _scrollC = ScrollController()..addListener(_onScroll);
  }

  void _onScroll() {
    if (!_scrollC.hasClients) return;
    final pos = _scrollC.position;
    if (pos.pixels >= pos.maxScrollExtent - 250) {
      ref.read(productSearchProvider.notifier).loadMore();
    }
  }

  @override
  void dispose() {
    _scrollC.removeListener(_onScroll);
    _scrollC.dispose();
    _searchC.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final searchState = ref.watch(productSearchProvider);
    final notifier = ref.read(productSearchProvider.notifier);

    // Keep text field in sync if query changes externally
    if (_searchC.text != searchState.query && !searchState.isLoading) {
      _searchC.text = searchState.query;
      _searchC.selection = TextSelection.fromPosition(
        TextPosition(offset: _searchC.text.length),
      );
    }

    final trimmedQuery = searchState.query.trim();

    return Scaffold(
      backgroundColor: context.background,
      body: SafeArea(
        child: Column(
          children: [
            // Pinned full-width search header (no cramped filter button in the same row)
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
                  constraints: const BoxConstraints(maxWidth: 1200),
                  child: ShopTopBar(
                    title: Tk.searchTitle.tr,
                    searchHint: 'ابحث عن منتج، ماركة، أو فئة...',
                    controller: _searchC,
                    onChanged: notifier.onQueryChanged,
                    onSubmitted: (val) =>
                        notifier.submitSearch(val, navigateToResults: false),
                    padding: EdgeInsets.zero,
                  ),
                ),
              ),
            ),

            // Modern Results Toolbar + Active Filters + Product Grid
            Expanded(
              child: LayoutBuilder(
                builder: (context, c) {
                  final w = c.maxWidth;
                  final isWide = w >= 760;
                  final contentW = w > 1200 ? 1200.0 : w;
                  final cols = contentW >= 900
                      ? 4
                      : AppBreakpoints.productGridColumns(contentW);

                  return Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: isWide ? 1200 : double.infinity,
                      ),
                      child: CustomScrollView(
                        controller: _scrollC,
                        physics: const BouncingScrollPhysics(),
                        slivers: [
                          // Results Summary & Filter Toolbar
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsetsDirectional.fromSTEB(
                                16,
                                14,
                                16,
                                10,
                              ),
                              child: Container(
                                padding: const EdgeInsetsDirectional.fromSTEB(
                                  14,
                                  10,
                                  10,
                                  10,
                                ),
                                decoration: BoxDecoration(
                                  color: context.card,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: context.border.withValues(
                                      alpha: 0.75,
                                    ),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Flexible(
                                                child: Text(
                                                  trimmedQuery.isNotEmpty
                                                      ? 'نتائج "$trimmedQuery"'
                                                      : 'نتائج البحث',
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    color: context.foreground,
                                                    fontWeight: FontWeight.w800,
                                                    fontSize: 14.5,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              if (!searchState.isLoading)
                                                Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 8,
                                                        vertical: 3,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: context.primary
                                                        .withValues(
                                                          alpha: context.isDark
                                                              ? 0.2
                                                              : 0.1,
                                                        ),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          999,
                                                        ),
                                                  ),
                                                  child: Text(
                                                    '${searchState.totalResults}',
                                                    style: TextStyle(
                                                      color: context.primary,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      fontSize: 12,
                                                    ),
                                                  ),
                                                ),
                                            ],
                                          ),
                                          if (searchState.activeFilters >
                                              0) ...[
                                            const SizedBox(height: 2),
                                            Text(
                                              '${searchState.activeFilters} فلتر مفعّل',
                                              style: TextStyle(
                                                color: context.mutedForeground,
                                                fontWeight: FontWeight.w600,
                                                fontSize: 11.5,
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    AppFilterButton(
                                      onTap: () =>
                                          notifier.openFilters(context),
                                      activeCount: searchState.activeFilters,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),

                          if (searchState.filterResult != null &&
                              searchState.activeFilters > 0)
                            SliverToBoxAdapter(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                ),
                                child: ActiveFiltersStrip(
                                  filter: searchState.filterResult!,
                                  facets: searchState.facets,
                                  resultsCount: searchState.isLoading
                                      ? null
                                      : searchState.totalResults,
                                  onUpdateFilter: notifier.setFilter,
                                  onClearAll: notifier.clearFilters,
                                  onOpenFilterSheet: () =>
                                      notifier.openFilters(context),
                                  padding: const EdgeInsets.only(bottom: 12),
                                ),
                              ),
                            ),

                          if (searchState.isLoading)
                            SliverFillRemaining(
                              hasScrollBody: false,
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: AppPageLoading(
                                  expanded: false,
                                  title: Tk.searchLoadingTitle.tr,
                                  subtitle: Tk.searchLoadingSubtitle.tr,
                                ),
                              ),
                            )
                          else if (searchState.results.isEmpty)
                            SliverFillRemaining(
                              hasScrollBody: false,
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: AppEmptyState(
                                  title: Tk.searchNoResultsTitle.tr,
                                  subtitle: Tk.searchNoResultsSubtitle.tr,
                                ),
                              ),
                            )
                          else ...[
                            SliverPadding(
                              padding: const EdgeInsetsDirectional.fromSTEB(
                                16,
                                6,
                                16,
                                12,
                              ),
                              sliver: SliverToBoxAdapter(
                                child: ProductGridSection(
                                  items: searchState.results,
                                  crossAxisCount: cols,
                                  childAspectRatio: w >= AppBreakpoints.compact
                                      ? 0.64
                                      : 0.66,
                                  onTap: notifier.openProduct,
                                ),
                              ),
                            ),
                            if (searchState.isLoadingMore)
                              const SliverToBoxAdapter(
                                child: Padding(
                                  padding: EdgeInsets.symmetric(vertical: 16),
                                  child: Center(
                                    child: SizedBox(
                                      width: 24,
                                      height: 24,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.5,
                                      ),
                                    ),
                                  ),
                                ),
                              )
                            else if (searchState.hasMore)
                              SliverToBoxAdapter(
                                child: Padding(
                                  padding: const EdgeInsetsDirectional.fromSTEB(
                                    16,
                                    4,
                                    16,
                                    24,
                                  ),
                                  child: Center(
                                    child: OutlinedButton(
                                      onPressed: notifier.loadMore,
                                      child: const Text('عرض المزيد'),
                                    ),
                                  ),
                                ),
                              )
                            else
                              const SliverToBoxAdapter(
                                child: SizedBox(height: 16),
                              ),
                          ],
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

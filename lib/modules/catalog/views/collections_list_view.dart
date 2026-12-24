import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/routing/app_nav.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/utils/app_breakpoints.dart';
import 'package:rwnaqk_frontend/core/widgets/app_network_image.dart';
import 'package:rwnaqk_frontend/core/widgets/common/app_action_icon_button.dart';
import 'package:rwnaqk_frontend/core/widgets/common/app_empty_state.dart';
import 'package:rwnaqk_frontend/core/widgets/common/app_error_state.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/product_collection_item.dart';
import 'package:rwnaqk_frontend/modules/catalog/providers/collections_providers.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/home_skeletons.dart';
import 'package:rwnaqk_frontend/routes/app_routes.dart';

/// شاشة التشكيلات بتصميم تحريري فاخر بهوية رونقك (العنابي والذهبي):
/// بطاقة غلاف رئيسية بارزة يتبعها أزواج بطاقات بورتريه كاملة الصورة بتدرج أنيق.
class CollectionsListView extends ConsumerStatefulWidget {
  const CollectionsListView({super.key});

  @override
  ConsumerState<CollectionsListView> createState() =>
      _CollectionsListViewState();
}

class _CollectionsListViewState extends ConsumerState<CollectionsListView> {
  final _scrollController = ScrollController();
  final _searchController = TextEditingController();
  bool _showSearch = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 260) {
      ref.read(collectionsListProvider.notifier).loadMore();
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _openCollection(ProductCollectionItem item) {
    AppNav.toNamed(AppRoutes.collectionDetails, arguments: item.slug);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(collectionsListProvider);
    final notifier = ref.read(collectionsListProvider.notifier);
    final searchVisible = _showSearch || state.search.isNotEmpty;

    return Scaffold(
      backgroundColor: context.background,
      appBar: AppBar(
        title: Text(
          Tk.collectionsTitle.tr,
          style: TextStyle(
            color: context.foreground,
            fontWeight: FontWeight.w900,
            fontSize: 18,
          ),
        ),
        centerTitle: true,
        backgroundColor: context.background,
        surfaceTintColor: Colors.transparent,
        leading: Padding(
          padding: const EdgeInsets.all(8),
          child: AppActionIconButton(
            icon: Icons.arrow_back_ios_new_rounded,
            onTap: () => Navigator.of(context).maybePop(),
            size: 38,
            iconSize: 18,
            backgroundColor: context.card,
            borderColor: context.border.withValues(alpha: 0.7),
            iconColor: context.foreground,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 12),
            child: AppActionIconButton(
              icon: searchVisible ? Icons.close_rounded : Icons.search_rounded,
              onTap: () {
                if (searchVisible) {
                  _searchController.clear();
                  notifier.updateSearch('');
                  setState(() => _showSearch = false);
                } else {
                  setState(() => _showSearch = true);
                }
              },
              size: 38,
              iconSize: 19,
              backgroundColor: context.card,
              borderColor: context.border.withValues(alpha: 0.7),
              iconColor: context.foreground,
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            child: searchVisible
                ? Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1160),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
                        child: TextField(
                          controller: _searchController,
                          onChanged: notifier.updateSearch,
                          textInputAction: TextInputAction.search,
                          autofocus: _showSearch && state.search.isEmpty,
                          decoration: InputDecoration(
                            hintText: Tk.collectionsSearchHint.tr,
                            prefixIcon: Icon(
                              Icons.search_rounded,
                              color: context.primary,
                            ),
                            suffixIcon: state.search.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.close_rounded),
                                    onPressed: () {
                                      _searchController.clear();
                                      notifier.updateSearch('');
                                    },
                                  )
                                : null,
                            filled: true,
                            fillColor: context.card,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide(color: context.border),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide(color: context.border),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide(
                                color: context.primary,
                                width: 1.4,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
          Expanded(child: _buildBody(context, state, notifier)),
        ],
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    CollectionsListState state,
    CollectionsListNotifier notifier,
  ) {
    if (state.isLoading && state.items.isEmpty) {
      return const _EditorialCollectionsSkeleton();
    }

    if (state.errorMessage != null && state.items.isEmpty) {
      return AppErrorState(
        subtitle: state.errorMessage,
        buttonText: Tk.commonRetry.tr,
        onRetry: () => notifier.loadInitial(isRefresh: true),
      );
    }

    if (state.items.isEmpty) {
      return AppEmptyState(
        title: Tk.collectionsEmptyTitle.tr,
        subtitle: Tk.collectionsEmptySubtitle.tr,
      );
    }

    final rows = _buildStructuredRows(state.items);

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxW = constraints.maxWidth;
        final isCompact = AppBreakpoints.isCompact(maxW);
        final isWide = maxW >= 760;
        final wideColumns = maxW >= 1080 ? 4 : 3;
        final padH = maxW >= 900
            ? 28.0
            : maxW >= 600
            ? 22.0
            : 16.0;

        final leadItem = state.items.first;
        final restItems = state.items.skip(1).toList(growable: false);

        return RefreshIndicator(
          color: context.primary,
          backgroundColor: context.card,
          onRefresh: () => notifier.loadInitial(isRefresh: true),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1160),
              child: CustomScrollView(
                controller: _scrollController,
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                slivers: [
                  SliverPadding(
                    padding: EdgeInsets.symmetric(horizontal: padH - 16),
                    sliver: const SliverToBoxAdapter(
                      child: _EditorialIntroHeader(),
                    ),
                  ),
                  if (isWide) ...[
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(padH, 4, padH, 16),
                      sliver: SliverToBoxAdapter(
                        child: _LeadEditorialCoverCard(
                          item: leadItem,
                          isCompact: false,
                          heroTag: 'collection-hero-${leadItem.slug}',
                          onTap: () => _openCollection(leadItem),
                        ),
                      ),
                    ),
                    if (restItems.isNotEmpty)
                      SliverPadding(
                        padding: EdgeInsets.fromLTRB(padH, 0, padH, 16),
                        sliver: SliverGrid(
                          key: const ValueKey('collections_wide_grid'),
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: wideColumns,
                                mainAxisSpacing: 16,
                                crossAxisSpacing: 16,
                                childAspectRatio: 0.94,
                              ),
                          delegate: SliverChildBuilderDelegate((
                            context,
                            index,
                          ) {
                            final item = restItems[index];
                            return _SquareEditorialTile(
                              item: item,
                              aspectRatio: 0.94,
                              onTap: () => _openCollection(item),
                            );
                          }, childCount: restItems.length),
                        ),
                      ),
                  ] else
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(padH, 4, padH, 16),
                      sliver: SliverList.separated(
                        itemCount: rows.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 14),
                        itemBuilder: (context, index) {
                          final row = rows[index];
                          return switch (row) {
                            _LeadCoverRow(:final item, :final isFirst) =>
                              _LeadEditorialCoverCard(
                                item: item,
                                isCompact: isCompact,
                                heroTag: isFirst
                                    ? 'collection-hero-${item.slug}'
                                    : null,
                                onTap: () => _openCollection(item),
                              ),
                            _SquarePairRow(:final first, :final second) =>
                              _SquareEditorialPair(
                                first: first,
                                second: second,
                                onTap: _openCollection,
                              ),
                          };
                        },
                      ),
                    ),
                  if (state.isLoadingMore)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 20),
                        child: Center(
                          child: SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: context.primary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  if (state.loadMoreError != null)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Flexible(
                              child: Text(
                                state.loadMoreError!,
                                style: TextStyle(
                                  color: context.mutedForeground,
                                  fontSize: 12.5,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            TextButton(
                              onPressed: notifier.loadMore,
                              child: Text(Tk.commonRetry.tr),
                            ),
                          ],
                        ),
                      ),
                    ),
                  const SliverToBoxAdapter(child: SizedBox(height: 24)),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  List<_CollectionRowSpec> _buildStructuredRows(
    List<ProductCollectionItem> items,
  ) {
    final rows = <_CollectionRowSpec>[];
    var i = 0;
    while (i < items.length) {
      if (i % 3 == 0) {
        rows.add(_LeadCoverRow(item: items[i], isFirst: i == 0));
        i += 1;
      } else {
        final second = (i + 1 < items.length) ? items[i + 1] : null;
        rows.add(_SquarePairRow(first: items[i], second: second));
        i += second != null ? 2 : 1;
      }
    }
    return rows;
  }
}

sealed class _CollectionRowSpec {
  const _CollectionRowSpec();
}

class _LeadCoverRow extends _CollectionRowSpec {
  final ProductCollectionItem item;
  final bool isFirst;

  const _LeadCoverRow({required this.item, required this.isFirst});
}

class _SquarePairRow extends _CollectionRowSpec {
  final ProductCollectionItem first;
  final ProductCollectionItem? second;

  const _SquarePairRow({required this.first, this.second});
}

class _EditorialIntroHeader extends StatelessWidget {
  const _EditorialIntroHeader();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 4,
                height: 24,
                decoration: BoxDecoration(
                  gradient: BrandGradients.luxuryGold,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  Tk.collectionsEditorialTitle.tr,
                  style: TextStyle(
                    color: context.foreground,
                    fontSize: 21,
                    fontWeight: FontWeight.w900,
                    height: 1.2,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 14),
            child: Text(
              Tk.collectionsEditorialSubtitle.tr,
              style: TextStyle(
                color: context.mutedForeground,
                fontSize: 13,
                fontWeight: FontWeight.w500,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LeadEditorialCoverCard extends StatelessWidget {
  final ProductCollectionItem item;
  final bool isCompact;
  final String? heroTag;
  final VoidCallback onTap;

  const _LeadEditorialCoverCard({
    required this.item,
    required this.isCompact,
    required this.heroTag,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final promo = item.promotionalText ?? item.description;
    final countLabel = Tk.collectionsProductsCount.trParams({
      'count': '${item.productsCount}',
    });

    Widget image = item.imageUrl != null
        ? AppNetworkImage(
            url: item.imageUrl!,
            fit: BoxFit.cover,
            alignment: Alignment.center,
          )
        : const _CollectionFallbackArt();

    if (heroTag != null) {
      image = Hero(tag: heroTag!, child: image);
    }

    return Semantics(
      button: true,
      label: item.title,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(22),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: context.border,
                width: 1.0,
              ),
              boxShadow: context.isDark
                  ? const []
                  : [
                      BoxShadow(
                        color: context.shadow.withValues(alpha: 0.08),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(21),
              child: AspectRatio(
                aspectRatio: isCompact ? 16 / 11 : 21 / 9,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    image,
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: const [0.0, 0.42, 1.0],
                          colors: [
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.14),
                            Colors.black.withValues(alpha: 0.78),
                          ],
                        ),
                      ),
                    ),
                    PositionedDirectional(
                      start: 16,
                      end: 16,
                      bottom: 16,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (item.productsCount > 0) ...[
                                  Text(
                                    countLabel,
                                    style: const TextStyle(
                                      color: BrandColors.gold,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                ],
                                Text(
                                  item.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: isCompact ? 20 : 24,
                                    fontWeight: FontWeight.w900,
                                    height: 1.15,
                                  ),
                                ),
                                if (promo != null) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    promo,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: Colors.white.withValues(
                                        alpha: 0.85,
                                      ),
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: context.primary,
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: Icon(
                              Icons.arrow_forward_rounded,
                              size: 18,
                              color: context.primaryForeground,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SquareEditorialPair extends StatelessWidget {
  final ProductCollectionItem first;
  final ProductCollectionItem? second;
  final ValueChanged<ProductCollectionItem> onTap;

  const _SquareEditorialPair({
    required this.first,
    required this.second,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: _SquareEditorialTile(item: first, onTap: () => onTap(first)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: second != null
              ? _SquareEditorialTile(item: second!, onTap: () => onTap(second!))
              : const SizedBox.shrink(),
        ),
      ],
    );
  }
}

class _SquareEditorialTile extends StatelessWidget {
  final ProductCollectionItem item;
  final VoidCallback onTap;
  final double aspectRatio;

  const _SquareEditorialTile({
    required this.item,
    required this.onTap,
    this.aspectRatio = 0.84,
  });

  @override
  Widget build(BuildContext context) {
    final countLabel = Tk.collectionsProductsCount.trParams({
      'count': '${item.productsCount}',
    });

    return Semantics(
      button: true,
      label: item.title,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: context.border,
                width: 1.0,
              ),
              boxShadow: context.isDark
                  ? const []
                  : [
                      BoxShadow(
                        color: context.shadow.withValues(alpha: 0.06),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(19),
              child: AspectRatio(
                aspectRatio: aspectRatio,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    item.imageUrl != null
                        ? AppNetworkImage(
                            url: item.imageUrl!,
                            fit: BoxFit.cover,
                            alignment: Alignment.center,
                          )
                        : const _CollectionFallbackArt(),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: const [0.35, 0.72, 1.0],
                          colors: [
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.28),
                            Colors.black.withValues(alpha: 0.78),
                          ],
                        ),
                      ),
                    ),
                    PositionedDirectional(
                      start: 12,
                      end: 12,
                      bottom: 12,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            item.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              height: 1.2,
                            ),
                          ),
                          if (item.productsCount > 0) ...[
                            const SizedBox(height: 3),
                            Text(
                              countLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: BrandColors.gold,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EditorialCollectionsSkeleton extends StatelessWidget {
  const _EditorialCollectionsSkeleton();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = AppBreakpoints.isCompact(constraints.maxWidth);

        return AppShimmer(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 920),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  // Matches _EditorialIntroHeader
                  Row(
                    children: const [
                      SkeletonBox.pill(width: 4, height: 24),
                      SizedBox(width: 10),
                      SkeletonBox(width: 190, height: 22, borderRadius: 8),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Padding(
                    padding: EdgeInsetsDirectional.only(start: 14),
                    child: SkeletonBox(width: 240, height: 14, borderRadius: 6),
                  ),
                  const SizedBox(height: 14),

                  // Matches _LeadEditorialCoverCard (16/11 or 21/9)
                  AspectRatio(
                    aspectRatio: isCompact ? 16 / 11 : 21 / 9,
                    child: Container(
                      decoration: BoxDecoration(
                        color: context.card,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: context.border.withValues(alpha: 0.6),
                        ),
                      ),
                      padding: const EdgeInsets.all(16),
                      child: const Align(
                        alignment: Alignment.bottomCenter,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  SkeletonBox(
                                    width: 64,
                                    height: 12,
                                    borderRadius: 6,
                                  ),
                                  SizedBox(height: 6),
                                  SkeletonBox(
                                    width: 170,
                                    height: 20,
                                    borderRadius: 8,
                                  ),
                                  SizedBox(height: 6),
                                  SkeletonBox(
                                    width: 200,
                                    height: 13,
                                    borderRadius: 6,
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(width: 12),
                            SkeletonBox.circle(size: 38),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Matches _SquareEditorialPair (0.84 portrait lookbook)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      Expanded(child: _LookbookTileSkeleton()),
                      SizedBox(width: 12),
                      Expanded(child: _LookbookTileSkeleton()),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _LookbookTileSkeleton extends StatelessWidget {
  const _LookbookTileSkeleton();

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 0.84,
      child: Container(
        decoration: BoxDecoration(
          color: context.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: context.border.withValues(alpha: 0.6)),
        ),
        padding: const EdgeInsets.all(12),
        child: const Column(
          mainAxisAlignment: MainAxisAlignment.end,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SkeletonBox(width: double.infinity, height: 15, borderRadius: 6),
            SizedBox(height: 6),
            SkeletonBox(width: 90, height: 15, borderRadius: 6),
            SizedBox(height: 6),
            SkeletonBox(width: 58, height: 11, borderRadius: 6),
          ],
        ),
      ),
    );
  }
}

class _CollectionFallbackArt extends StatelessWidget {
  const _CollectionFallbackArt();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(gradient: BrandGradients.royalBurgundy),
      alignment: Alignment.center,
      child: Icon(
        Icons.style_outlined,
        size: 36,
        color: BrandColors.gold.withValues(alpha: 0.80),
      ),
    );
  }
}

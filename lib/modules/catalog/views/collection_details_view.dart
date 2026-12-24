import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/utils/app_breakpoints.dart';
import 'package:rwnaqk_frontend/core/widgets/app_network_image.dart';
import 'package:rwnaqk_frontend/core/widgets/common/app_action_icon_button.dart';
import 'package:rwnaqk_frontend/core/widgets/common/app_empty_state.dart';
import 'package:rwnaqk_frontend/core/widgets/common/app_error_state.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/product_collection_item.dart';
import 'package:rwnaqk_frontend/modules/catalog/providers/collections_providers.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/listing_grid.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/home_skeletons.dart';

/// شاشة تفاصيل التشكيلة بهوية رونقك الفاخرة (Editorial Lookbook) مع Hero Image
/// ومعلومات التشكيلة وشبكة المنتجات المشتركة.
class CollectionDetailsView extends ConsumerStatefulWidget {
  final String slug;

  const CollectionDetailsView({super.key, required this.slug});

  @override
  ConsumerState<CollectionDetailsView> createState() =>
      _CollectionDetailsViewState();
}

class _CollectionDetailsViewState extends ConsumerState<CollectionDetailsView> {
  final _scrollController = ScrollController();
  final _productsHeaderKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 260) {
      ref
          .read(collectionDetailsProvider(widget.slug).notifier)
          .loadMoreProducts();
    }
  }

  void _scrollToProducts() {
    final targetContext = _productsHeaderKey.currentContext;
    if (targetContext != null) {
      Scrollable.ensureVisible(
        targetContext,
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(collectionDetailsProvider(widget.slug));
    final notifier = ref.read(collectionDetailsProvider(widget.slug).notifier);
    final isWideScreen = MediaQuery.of(context).size.width >= 760;
    final showShopCta =
        !isWideScreen && state.collection != null && state.products.isNotEmpty;

    return Scaffold(
      backgroundColor: context.background,
      bottomNavigationBar: showShopCta
          ? SafeArea(
              top: false,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final w = constraints.maxWidth;
                  final padH = w > 640 ? (w - 640) / 2 + 16.0 : 16.0;
                  return Container(
                    padding: EdgeInsets.fromLTRB(padH, 8, padH, 12),
                    decoration: BoxDecoration(
                      color: context.background,
                      border: Border(
                        top: BorderSide(color: context.border),
                      ),
                    ),
                    child: SizedBox(
                      height: 48,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: context.primary,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: FilledButton.icon(
                          onPressed: _scrollToProducts,
                          icon: Icon(
                            Icons.arrow_downward_rounded,
                            size: 18,
                            color: context.primaryForeground,
                          ),
                          label: Text(
                            Tk.collectionsShopAction.tr,
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: context.primaryForeground,
                            ),
                          ),
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            shadowColor: Colors.transparent,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            )
          : null,
      body: _buildBody(context, state, notifier),
    );
  }

  Widget _buildBody(
    BuildContext context,
    CollectionDetailsState state,
    CollectionDetailsNotifier notifier,
  ) {
    if (state.isLoading && state.collection == null) {
      return const _CollectionDetailsSkeleton();
    }

    if (state.errorMessage != null && state.collection == null) {
      return Scaffold(
        backgroundColor: context.background,
        appBar: AppBar(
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
        ),
        body: AppErrorState(
          subtitle: state.errorMessage,
          buttonText: Tk.commonRetry.tr,
          onRetry: () => notifier.loadInitial(isRefresh: true),
        ),
      );
    }

    final collection = state.collection;
    if (collection == null) {
      return Scaffold(
        backgroundColor: context.background,
        appBar: AppBar(
          backgroundColor: context.background,
          surfaceTintColor: Colors.transparent,
        ),
        body: AppEmptyState(
          title: Tk.collectionsEmptyTitle.tr,
          subtitle: Tk.collectionsEmptySubtitle.tr,
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxW = constraints.maxWidth;
        final isWide = maxW >= 760;
        final heroHeight = (constraints.maxHeight * 0.40).clamp(220.0, 360.0);

        if (isWide) {
          final sidebarWidth = (maxW * 0.32).clamp(276.0, 360.0);
          final count = collection.productsCount > 0
              ? collection.productsCount
              : state.products.length;
          return Column(
            children: [
              AppBar(
                backgroundColor: context.background,
                surfaceTintColor: Colors.transparent,
                elevation: 0,
                centerTitle: true,
                title: Text(
                  Tk.collectionsTitle.tr,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: context.mutedForeground,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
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
              ),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1280),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                      child: Row(
                        key: const ValueKey('collection_wide_two_pane'),
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // اللوحة الجانبية الثابتة للتشكيلة (صورة + قصة التشكيلة)
                          SizedBox(
                            width: sidebarWidth,
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.only(bottom: 24),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: context.card,
                                  borderRadius: BorderRadius.circular(22),
                                  border: Border.all(
                                    color: context.isDark
                                        ? BrandColors.gold.withValues(
                                            alpha: 0.24,
                                          )
                                        : context.border.withValues(
                                            alpha: 0.75,
                                          ),
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: context.shadow.withValues(
                                        alpha: context.isDark ? 0.22 : 0.06,
                                      ),
                                      blurRadius: 18,
                                      offset: const Offset(0, 8),
                                    ),
                                  ],
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    AspectRatio(
                                      aspectRatio: 0.96,
                                      child: Stack(
                                        fit: StackFit.expand,
                                        children: [
                                          Hero(
                                            tag:
                                                'collection-hero-${collection.slug}',
                                            child: collection.imageUrl != null
                                                ? AppNetworkImage(
                                                    url: collection.imageUrl!,
                                                    fit: BoxFit.cover,
                                                    alignment: Alignment.center,
                                                  )
                                                : const _CollectionFallbackArt(),
                                          ),
                                          DecoratedBox(
                                            decoration: BoxDecoration(
                                              gradient: LinearGradient(
                                                begin: Alignment.topCenter,
                                                end: Alignment.bottomCenter,
                                                stops: const [0.52, 1.0],
                                                colors: [
                                                  Colors.transparent,
                                                  context.card.withValues(
                                                    alpha: 0.92,
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                          if (count > 0)
                                            PositionedDirectional(
                                              top: 12,
                                              start: 12,
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 10,
                                                      vertical: 5,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: BrandColors
                                                      .burgundyDark
                                                      .withValues(alpha: 0.82),
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                        999,
                                                      ),
                                                  border: Border.all(
                                                    color: BrandColors.gold
                                                        .withValues(
                                                          alpha: 0.65,
                                                        ),
                                                  ),
                                                ),
                                                child: Text(
                                                  Tk.collectionsProductsCount
                                                      .trParams({
                                                        'count': '$count',
                                                      }),
                                                  style: const TextStyle(
                                                    color: BrandColors.gold,
                                                    fontSize: 11.5,
                                                    fontWeight: FontWeight.w800,
                                                  ),
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                    _EditorialCollectionInfo(
                                      collection: collection,
                                      fallbackCount: state.products.length,
                                      horizontalPadding: 18,
                                      showDivider: false,
                                      showCountLabel: false,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 20),

                          // شبكة المنتجات القابلة للتمرير بجانب التشكيلة
                          Expanded(
                            child: RefreshIndicator(
                              color: context.primary,
                              backgroundColor: context.card,
                              onRefresh: () =>
                                  notifier.loadInitial(isRefresh: true),
                              child: CustomScrollView(
                                controller: _scrollController,
                                physics: const AlwaysScrollableScrollPhysics(
                                  parent: BouncingScrollPhysics(),
                                ),
                                slivers: [
                                  SliverToBoxAdapter(
                                    child: Padding(
                                      key: _productsHeaderKey,
                                      padding: const EdgeInsets.fromLTRB(
                                        4,
                                        4,
                                        4,
                                        14,
                                      ),
                                      child: Row(
                                        children: [
                                          Container(
                                            width: 4,
                                            height: 18,
                                            decoration: BoxDecoration(
                                              gradient:
                                                  BrandGradients.luxuryGold,
                                              borderRadius:
                                                  BorderRadius.circular(99),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              Tk.collectionsProductsTitle.tr,
                                              style: TextStyle(
                                                color: context.foreground,
                                                fontSize: 17,
                                                fontWeight: FontWeight.w900,
                                              ),
                                            ),
                                          ),
                                          if (collection.productsCount > 0 ||
                                              state.products.isNotEmpty)
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 10,
                                                    vertical: 4,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: context.card,
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                                border: Border.all(
                                                  color: context.isDark
                                                      ? BrandColors.gold
                                                            .withValues(
                                                              alpha: 0.25,
                                                            )
                                                      : context.border,
                                                ),
                                              ),
                                              child: Text(
                                                Tk.collectionsProductsCount
                                                    .trParams({
                                                      'count':
                                                          '${collection.productsCount > 0 ? collection.productsCount : state.products.length}',
                                                    }),
                                                style: TextStyle(
                                                  color: context.isDark
                                                      ? BrandColors.gold
                                                      : context.primary,
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  if (state.products.isEmpty)
                                    SliverFillRemaining(
                                      hasScrollBody: false,
                                      child: Padding(
                                        padding: const EdgeInsets.all(24),
                                        child: AppEmptyState(
                                          title:
                                              Tk.collectionsNoProductsTitle.tr,
                                          subtitle: Tk
                                              .collectionsNoProductsSubtitle
                                              .tr,
                                        ),
                                      ),
                                    )
                                  else ...[
                                    ListingGridSliver(
                                      items: state.products,
                                      horizontalPadding: 4,
                                    ),
                                    if (state.isLoadingMore)
                                      SliverToBoxAdapter(
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 20,
                                          ),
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
                                          padding: const EdgeInsets.fromLTRB(
                                            16,
                                            8,
                                            16,
                                            20,
                                          ),
                                          child: Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              Flexible(
                                                child: Text(
                                                  state.loadMoreError!,
                                                  style: TextStyle(
                                                    color:
                                                        context.mutedForeground,
                                                    fontSize: 12.5,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 10),
                                              TextButton(
                                                onPressed:
                                                    notifier.loadMoreProducts,
                                                child: Text(Tk.commonRetry.tr),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                  ],
                                  const SliverToBoxAdapter(
                                    child: SizedBox(height: 28),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        }

        return RefreshIndicator(
          color: context.primary,
          backgroundColor: context.card,
          onRefresh: () => notifier.loadInitial(isRefresh: true),
          child: CustomScrollView(
            controller: _scrollController,
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            slivers: [
              SliverAppBar(
                expandedHeight: heroHeight,
                pinned: true,
                stretch: true,
                backgroundColor: context.background,
                surfaceTintColor: Colors.transparent,
                leading: Padding(
                  padding: const EdgeInsets.all(8),
                  child: AppActionIconButton(
                    icon: Icons.arrow_back_ios_new_rounded,
                    onTap: () => Navigator.of(context).maybePop(),
                    size: 38,
                    iconSize: 18,
                    backgroundColor: context.background.withValues(alpha: 0.85),
                    borderColor: context.border,
                    iconColor: context.foreground,
                  ),
                ),
                flexibleSpace: FlexibleSpaceBar(
                  collapseMode: CollapseMode.parallax,
                  background: Stack(
                    fit: StackFit.expand,
                    children: [
                      Hero(
                        tag: 'collection-hero-${collection.slug}',
                        child: collection.imageUrl != null
                            ? AppNetworkImage(
                                url: collection.imageUrl!,
                                fit: BoxFit.cover,
                                alignment: Alignment.center,
                              )
                            : const _CollectionFallbackArt(),
                      ),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            stops: const [0.0, 0.58, 1.0],
                            colors: [
                              Colors.black.withValues(alpha: 0.25),
                              Colors.transparent,
                              context.background,
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: _EditorialCollectionInfo(
                  collection: collection,
                  fallbackCount: state.products.length,
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  key: _productsHeaderKey,
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
                  child: Row(
                    children: [
                      Container(
                        width: 4,
                        height: 18,
                        decoration: BoxDecoration(
                          color: context.primary,
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          Tk.collectionsProductsTitle.tr,
                          style: TextStyle(
                            color: context.foreground,
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      if (collection.productsCount > 0 ||
                          state.products.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: context.card,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: context.border),
                          ),
                          child: Text(
                            Tk.collectionsProductsCount.trParams({
                              'count':
                                  '${collection.productsCount > 0 ? collection.productsCount : state.products.length}',
                            }),
                            style: TextStyle(
                              color: context.primary,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              if (state.products.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: AppEmptyState(
                      title: Tk.collectionsNoProductsTitle.tr,
                      subtitle: Tk.collectionsNoProductsSubtitle.tr,
                    ),
                  ),
                )
              else ...[
                ListingGridSliver(items: state.products),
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
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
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
                            onPressed: notifier.loadMoreProducts,
                            child: Text(Tk.commonRetry.tr),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
              const SliverToBoxAdapter(child: SizedBox(height: 28)),
            ],
          ),
        );
      },
    );
  }
}

class _EditorialCollectionInfo extends StatelessWidget {
  final ProductCollectionItem collection;
  final int fallbackCount;
  final double horizontalPadding;
  final bool showDivider;
  final bool showCountLabel;

  const _EditorialCollectionInfo({
    required this.collection,
    required this.fallbackCount,
    this.horizontalPadding = 16,
    this.showDivider = true,
    this.showCountLabel = true,
  });

  @override
  Widget build(BuildContext context) {
    final promo = collection.promotionalText;
    final description = collection.description;
    final count = collection.productsCount > 0
        ? collection.productsCount
        : fallbackCount;

    return Padding(
      padding: EdgeInsets.fromLTRB(horizontalPadding, 4, horizontalPadding, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (showCountLabel && count > 0) ...[
            Text(
              Tk.collectionsProductsCount.trParams({'count': '$count'}),
              style: TextStyle(
                color: context.primary,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
          ],
          Text(
            collection.title,
            style: TextStyle(
              color: context.foreground,
              fontSize: 25,
              fontWeight: FontWeight.w900,
              height: 1.2,
            ),
          ),
          if (promo != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsetsDirectional.only(start: 10),
              decoration: BoxDecoration(
                border: BorderDirectional(
                  start: BorderSide(color: context.primary, width: 3),
                ),
              ),
              child: Text(
                promo,
                style: TextStyle(
                  color: context.primary,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  height: 1.4,
                ),
              ),
            ),
          ],
          if (description != null) ...[
            const SizedBox(height: 10),
            Text(
              description,
              style: TextStyle(
                color: context.mutedForeground,
                fontSize: 13.5,
                height: 1.55,
              ),
            ),
          ],
          if (showDivider) ...[
            const SizedBox(height: 18),
            Divider(height: 1, color: context.border),
          ],
        ],
      ),
    );
  }
}

class _CollectionDetailsSkeleton extends StatelessWidget {
  const _CollectionDetailsSkeleton();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxW = constraints.maxWidth;
        final isWide = maxW >= 760;
        final heroHeight = isWide
            ? (constraints.maxHeight * 0.36).clamp(240.0, 320.0)
            : (constraints.maxHeight * 0.40).clamp(220.0, 360.0);
        final cols = AppBreakpoints.productGridColumns(constraints.maxWidth);

        return AppShimmer(
          child: CustomScrollView(
            physics: const NeverScrollableScrollPhysics(),
            slivers: [
              // Matches SliverAppBar hero height + back button
              SliverToBoxAdapter(
                child: SizedBox(
                  height: heroHeight,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      const SkeletonBox(
                        width: double.infinity,
                        height: double.infinity,
                        borderRadius: 0,
                      ),
                      const SafeArea(
                        bottom: false,
                        child: Align(
                          alignment: AlignmentDirectional.topStart,
                          child: Padding(
                            padding: EdgeInsets.all(12),
                            child: SkeletonBox.circle(size: 38),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // Matches _EditorialCollectionInfo
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SkeletonBox(width: 72, height: 12, borderRadius: 6),
                      const SizedBox(height: 8),
                      const SkeletonBox(
                        width: 220,
                        height: 26,
                        borderRadius: 8,
                      ),
                      const SizedBox(height: 10),
                      const SkeletonBox(
                        width: 180,
                        height: 16,
                        borderRadius: 6,
                      ),
                      const SizedBox(height: 10),
                      const SkeletonBox(
                        width: double.infinity,
                        height: 14,
                        borderRadius: 6,
                      ),
                      const SizedBox(height: 6),
                      const SkeletonBox(
                        width: 240,
                        height: 14,
                        borderRadius: 6,
                      ),
                      const SizedBox(height: 18),
                      Divider(
                        height: 1,
                        color: context.border.withValues(alpha: 0.4),
                      ),
                    ],
                  ),
                ),
              ),
              // Matches products header row
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(16, 6, 16, 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      SkeletonBox(width: 130, height: 18, borderRadius: 6),
                      SkeletonBox.pill(width: 68, height: 24),
                    ],
                  ),
                ),
              ),
              // Matches ListingGridSliver product cards
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: HomeProductGridSkeleton(crossAxisCount: cols),
                ),
              ),
            ],
          ),
        );
      },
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
        size: 42,
        color: BrandColors.gold.withValues(alpha: 0.85),
      ),
    );
  }
}

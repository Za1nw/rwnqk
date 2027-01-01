import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/routing/app_nav.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/utils/app_money_utils.dart';
import 'package:rwnaqk_frontend/core/widgets/common/app_empty_state.dart';
import 'package:rwnaqk_frontend/modules/cart/providers/cart_providers.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/discovery_event_batch_queue.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/engaged_view_timer.dart';
import 'package:rwnaqk_frontend/modules/catalog/providers/catalog_providers.dart';
import 'package:rwnaqk_frontend/modules/catalog/providers/discovery_providers.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/product_details_header_card.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/product_details_skeleton.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/product_reviews_section.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/product_size_guide_sheet.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/product_specifications_card.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/product_variants_sheet.dart';
import 'package:rwnaqk_frontend/modules/checkout/widgets/product_grid_section.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_product_item.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/home_skeletons.dart';
import 'package:rwnaqk_frontend/routes/app_routes.dart';

const double _sectionGap = 16;
const double _innerGap = 10;
const double _gridSpacing = 12;

class ProductDetailsScreen extends ConsumerStatefulWidget {
  const ProductDetailsScreen({super.key});

  @override
  ConsumerState<ProductDetailsScreen> createState() =>
      _ProductDetailsScreenState();
}

class _ProductDetailsScreenState extends ConsumerState<ProductDetailsScreen>
    with WidgetsBindingObserver {
  bool _initialized = false;
  late String _productId;
  HomeProductItem? _initialItem;
  final ScrollController _scrollController = ScrollController();
  final ValueNotifier<double> _appBarOpacity = ValueNotifier<double>(0.0);
  EngagedViewTimer? _engagedViewTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scrollController.addListener(_onScroll);
  }

  bool _isScreenEffectivelyVisible() {
    if (!mounted) return false;
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (lifecycle != null && lifecycle != AppLifecycleState.resumed) {
      return false;
    }
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) {
      return false;
    }
    return TickerMode.valuesOf(context).enabled;
  }

  void _syncEngagedViewTimer() {
    final timer = _engagedViewTimer;
    if (timer == null) return;
    timer.setActive(_isScreenEffectivelyVisible());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _syncEngagedViewTimer();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final offset = _scrollController.offset;
    final next = ((offset - 40) / 140).clamp(0.0, 1.0);
    if ((next - _appBarOpacity.value).abs() > 0.02 ||
        (next == 0 && _appBarOpacity.value != 0) ||
        (next == 1 && _appBarOpacity.value != 1)) {
      _appBarOpacity.value = next;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _engagedViewTimer?.dispose();
    _engagedViewTimer = null;
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    _appBarOpacity.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      final args = ModalRoute.of(context)?.settings.arguments;
      HomeProductItem? item;
      String extractedId = '';
      if (args is HomeProductItem) {
        item = args;
        extractedId = args.id.trim();
      } else if (args is Map) {
        if (args['item'] is HomeProductItem) {
          item = args['item'] as HomeProductItem;
          extractedId = item.id.trim();
        } else if (args['item'] is Map) {
          try {
            item = HomeProductItem.fromJson(
              Map<String, dynamic>.from(args['item'] as Map),
            );
            extractedId = item.id.trim();
          } catch (_) {
            extractedId =
                (args['id'] ?? args['productId'])?.toString().trim() ?? '';
          }
        } else if (args.containsKey('title') || args.containsKey('name')) {
          try {
            item = HomeProductItem.fromJson(Map<String, dynamic>.from(args));
            extractedId = item.id.trim();
          } catch (_) {
            extractedId =
                (args['id'] ?? args['productId'])?.toString().trim() ?? '';
          }
        } else {
          extractedId =
              (args['id'] ?? args['productId'])?.toString().trim() ?? '';
        }
        if (extractedId.isEmpty) {
          extractedId =
              (args['id'] ?? args['productId'])?.toString().trim() ?? '';
        }
      } else if (args is String) {
        extractedId = args.trim();
      }
      _productId = extractedId;
      _initialItem = _productId.isNotEmpty ? item : null;

      if (_productId.isNotEmpty) {
        final parsedPid = int.tryParse(_productId);
        if (parsedPid != null && parsedPid > 0) {
          _engagedViewTimer = EngagedViewTimer(
            onEngaged: () {
              if (!mounted || !_isScreenEffectivelyVisible()) return;
              final queue = ref.read(discoveryEventQueueProvider);
              final flusher = ref.read(discoveryEventFlusherProvider);
              if (queue.enqueue(
                productId: parsedPid,
                type: DiscoveryClientEventType.engagedView,
                dedupSessionKey: 'engaged_$_productId',
              )) {
                flusher.onEventEnqueued(isStrongSignal: true);
              }
            },
          );
        }
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          ref
              .read(productDetailsFamily(_productId).notifier)
              .loadProduct(initialItem: item, args: args);
          _syncEngagedViewTimer();
        });
      }
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _syncEngagedViewTimer();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_productId.isEmpty) {
      return Scaffold(
        backgroundColor: context.background,
        appBar: AppBar(
          backgroundColor: context.background,
          elevation: 0,
          leading: IconButton(
            icon: Icon(
              Icons.arrow_back_ios_new_rounded,
              size: 18,
              color: context.foreground,
            ),
            onPressed: () => Navigator.maybePop(context),
          ),
          centerTitle: true,
          title: Text(
            Tk.commonNotFound.tr,
            style: TextStyle(
              color: context.foreground,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const AppEmptyState(
                  title: Tk.commonNotFound,
                  subtitle: Tk.commonPleaseTryAgain,
                  icon: Icons.inventory_2_outlined,
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: context.primary,
                    foregroundColor: context.primaryForeground,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () => Navigator.maybePop(context),
                  icon: const Icon(Icons.arrow_back_rounded, size: 18),
                  label: Text(
                    Tk.commonBack.tr,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final state = ref.watch(productDetailsFamily(_productId));
    final notifier = ref.read(productDetailsFamily(_productId).notifier);
    final width = MediaQuery.of(context).size.width;

    final justCols = width >= 1100
        ? 4
        : width >= 780
        ? 3
        : 2;

    final hasVars = state.product != null
        ? state.hasVariations
        : (_initialItem?.hasVariation ?? false);

    final hasGuide = state.product != null
        ? state.hasSizeGuide
        : (_initialItem?.hasSizeGuide ?? false);

    return Scaffold(
      backgroundColor: context.background,
      extendBodyBehindAppBar: true,
      appBar: _ProductDetailsAppBar(
        title: state.brand.isNotEmpty ? state.brand : state.title,
        onShare: notifier.shareProduct,
        opacityListenable: _appBarOpacity,
      ),
      bottomNavigationBar: state.isLoading || state.product == null
          ? (state.isLoading
                ? const ProductDetailsBottomBarSkeleton()
                : const SizedBox.shrink())
          : _BottomBar(
              isFavorite: state.isFavorite,
              isOutOfStock: state.isOutOfStock,
              onFavorite: () => notifier.toggleFavorite(context),
              onAdd: () => notifier.addToCart(context),
              onBuy: () => notifier.buyNow(context),
            ),
      body: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final maxW = constraints.maxWidth;
            final isWideLayout = maxW >= 860;
            final isSplitHeader = maxW >= 720;
            final padH = maxW >= 900
                ? 28.0
                : maxW >= 600
                ? 20.0
                : 12.0;
            final topInset = isSplitHeader
                ? MediaQuery.of(context).padding.top + kToolbarHeight + 8
                : 0.0;

            if (state.isLoading) {
              return Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1180),
                  child: ProductDetailsSkeleton(
                    crossAxisCount: justCols,
                    hasVariations: hasVars,
                    hasSizeGuide: hasGuide,
                  ),
                ),
              );
            }

            if (state.product == null) {
              return Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.error_outline_rounded,
                          size: 64,
                          color: context.primary,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          state.errorMessage ??
                              'المنتج غير متاح حالياً أو تعذر الاتصال بالخادم',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: context.primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 12,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: () {
                            notifier.loadProduct(initialItem: _initialItem);
                          },
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text('إعادة المحاولة'),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }

            final specsCard = ProductSpecificationsCard(
              description: state.description,
            );
            final reviewsSection = ProductReviewsSection(
              reviews: state.reviews,
              onViewAll: () => AppNav.toNamed(
                AppRoutes.reviews,
                arguments: {'reviews': state.reviews},
              ),
              onGoToOrders: () => AppNav.toNamed(AppRoutes.orders),
            );

            return SingleChildScrollView(
              controller: _scrollController,
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                isSplitHeader ? padH : 0,
                topInset,
                isSplitHeader ? padH : 0,
                28,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1180),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 1. Header Card (معرض الصور يمتد خلف شريط العنوان على الهاتف)
                      ProductDetailsHeaderCard(
                        images: state.images,
                        selectedImageIndex: state.selectedImageIndex,
                        fullBleedGallery: !isSplitHeader,
                        contentHorizontalPadding: isSplitHeader ? 4 : padH,
                        title: state.title,
                        shortDescription: state.shortDescription,
                        description: state.description,
                        brand: state.brand,
                        priceText: AppMoneyUtils.riyal(state.unitPrice),
                        oldPriceText: state.hasDiscount
                            ? AppMoneyUtils.riyal(state.price)
                            : null,
                        discountText: state.discountBadgeText,
                        timerWidget: null,
                        rating: state.hasReviews ? state.averageRating : null,
                        reviewsCount: state.hasReviews
                            ? state.reviewsCount
                            : null,
                        infoText: state.isOutOfStock ? 'غير متوفر' : 'متوفر',
                        hasVariations: state.hasVariations,
                        selectedChips: state.selectedOptionChips,
                        attributeGroups: state.attributeGroups,
                        selectedAttributes: state.selectedAttributes,
                        onSelectAttribute: notifier.selectAttribute,
                        isOptionCompatible: state.isOptionCompatible,
                        isOptionInStock: state.isOptionInStock,
                        hasSizeGuide: state.hasSizeGuide,
                        onSizeGuideTap: state.hasSizeGuide
                            ? () => ProductSizeGuideSheet.show(
                                context,
                                sizeGuide: state.sizeGuide,
                                currentSelectedSize: state.selectedSize,
                              )
                            : null,
                        quantity: state.quantity,
                        minQuantity: state.minPurchaseQuantity,
                        maxQuantity: state.maxAllowedQuantity,
                        purchaseLimitText: state.purchaseLimitText,
                        onIncrementQuantity:
                            state.maxAllowedQuantity == null ||
                                state.quantity < state.maxAllowedQuantity!
                            ? notifier.incrementQuantity
                            : null,
                        onDecrementQuantity:
                            state.quantity > state.minPurchaseQuantity
                            ? notifier.decrementQuantity
                            : null,
                        totalPriceText: AppMoneyUtils.riyal(state.totalPrice),
                        onOpenVariantsSheet: () => ProductVariantsSheet.show(
                          context,
                          productId: _productId,
                        ),
                        onShare: notifier.shareProduct,
                      ),

                      const SizedBox(height: _sectionGap),

                      // 2 & 3. Specifications + Reviews (جنباً إلى جنب على الشاشات الكبيرة)
                      Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: isSplitHeader ? 0 : padH,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (isWideLayout)
                              Row(
                                key: const ValueKey(
                                  'product_details_specs_reviews_row',
                                ),
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(flex: 5, child: specsCard),
                                  const SizedBox(width: _sectionGap),
                                  Expanded(flex: 6, child: reviewsSection),
                                ],
                              )
                            else ...[
                              specsCard,
                              const SizedBox(height: _sectionGap),
                              reviewsSection,
                            ],

                            const SizedBox(height: _sectionGap),

                            // 4. Similar Products
                            Row(
                              children: [
                                Container(
                                  width: 4,
                                  height: 18,
                                  decoration: BoxDecoration(
                                    color: context.primary,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  Tk.productDetailsSimilarProducts.tr,
                                  style: TextStyle(
                                    color: context.foreground,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 16.5,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: _innerGap),
                            if (state.isLoadingSimilar &&
                                state.recommended.isEmpty)
                              HomeProductGridSkeleton(crossAxisCount: justCols)
                            else if (state.recommended.isNotEmpty)
                              ProductGridSection(
                                items: state.recommended,
                                crossAxisCount: justCols,
                                crossAxisSpacing: _gridSpacing,
                                mainAxisSpacing: _gridSpacing,
                                onTap: (p) => AppNav.toNamed(
                                  AppRoutes.product,
                                  arguments: {
                                    'item': p,
                                    'mostPopular': state.mostPopular,
                                    'recommended': state.recommended,
                                    'reviews': state.reviews,
                                  },
                                ),
                                childAspectRatio: 1.0,
                              )
                            else
                              const HomeSectionEmptyWidget(
                                message: 'لا توجد منتجات مشابهة متاحة حالياً',
                                icon: Icons.inventory_2_outlined,
                                height: 110,
                              ),
                            const SizedBox(height: _sectionGap),
                          ],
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
    );
  }
}

class _ProductDetailsAppBar extends ConsumerWidget
    implements PreferredSizeWidget {
  final String title;
  final VoidCallback onShare;
  final ValueNotifier<double> opacityListenable;

  const _ProductDetailsAppBar({
    required this.title,
    required this.onShare,
    required this.opacityListenable,
  });

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(cartProvider.select((s) => s.itemsCount));

    return ValueListenableBuilder<double>(
      valueListenable: opacityListenable,
      builder: (context, opacity, _) {
        final solid = opacity > 0.55;
        final iconColor = solid ? context.foreground : Colors.white;

        return AppBar(
          backgroundColor: context.background.withValues(alpha: opacity),
          elevation: 0,
          scrolledUnderElevation: 0,
          surfaceTintColor: Colors.transparent,
          bottom: opacity > 0.85
              ? PreferredSize(
                  preferredSize: const Size.fromHeight(0.7),
                  child: Divider(
                    height: 0.7,
                    thickness: 0.7,
                    color: context.border.withValues(
                      alpha: (opacity - 0.85) / 0.15 * 0.65,
                    ),
                  ),
                )
              : null,
          leading: Center(
            child: _FloatingAppBarButton(
              frosted: !solid,
              onPressed: () => Navigator.maybePop(context),
              icon: Icons.arrow_back_ios_new_rounded,
              iconColor: iconColor,
              iconSize: 16,
            ),
          ),
          centerTitle: true,
          title: Opacity(
            opacity: opacity,
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: context.foreground,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          actions: [
            _FloatingAppBarButton(
              frosted: !solid,
              onPressed: () {
                HapticFeedback.lightImpact();
                onShare();
              },
              icon: Icons.share_outlined,
              iconColor: iconColor,
              iconSize: 17,
            ),
            const SizedBox(width: 8),
            Stack(
              clipBehavior: Clip.none,
              children: [
                _FloatingAppBarButton(
                  frosted: !solid,
                  onPressed: () => AppNav.toNamed(AppRoutes.cart),
                  icon: Icons.shopping_bag_outlined,
                  iconColor: iconColor,
                  iconSize: 18,
                ),
                if (count > 0)
                  PositionedDirectional(
                    top: -2,
                    end: -2,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: context.primary,
                        shape: BoxShape.circle,
                      ),
                      constraints: const BoxConstraints(
                        minWidth: 16,
                        minHeight: 16,
                      ),
                      child: Center(
                        child: Text(
                          '$count',
                          style: TextStyle(
                            color: context.primaryForeground,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            height: 1.0,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 10),
          ],
        );
      },
    );
  }
}

class _FloatingAppBarButton extends StatelessWidget {
  final bool frosted;
  final VoidCallback onPressed;
  final IconData icon;
  final Color iconColor;
  final double iconSize;

  const _FloatingAppBarButton({
    required this.frosted,
    required this.onPressed,
    required this.icon,
    required this.iconColor,
    this.iconSize = 17,
  });

  @override
  Widget build(BuildContext context) {
    final button = Material(
      color: frosted
          ? Colors.black.withValues(alpha: 0.26)
          : Colors.transparent,
      shape: CircleBorder(
        side: frosted
            ? BorderSide(
                color: Colors.white.withValues(alpha: 0.24),
                width: 0.6,
              )
            : BorderSide.none,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 36,
          height: 36,
          child: Icon(icon, size: iconSize, color: iconColor),
        ),
      ),
    );

    if (!frosted) return button;

    return ClipOval(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: button,
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  final bool isFavorite;
  final bool isOutOfStock;
  final VoidCallback onFavorite;
  final VoidCallback onAdd;
  final VoidCallback onBuy;

  const _BottomBar({
    required this.isFavorite,
    this.isOutOfStock = false,
    required this.onFavorite,
    required this.onAdd,
    required this.onBuy,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final padH = w > 760 ? (w - 760) / 2 + 16.0 : 14.0;
          return Container(
            height: 72,
            padding: EdgeInsets.symmetric(horizontal: padH, vertical: 11),
            decoration: BoxDecoration(
              color: context.background,
              border: Border(
                top: BorderSide(
                  color: context.border.withValues(alpha: 0.65),
                  width: 0.8,
                ),
              ),
            ),
            child: Row(
              children: [
                // Wishlist Favorite Button
                InkWell(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    onFavorite();
                  },
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: isFavorite
                          ? const Color(0xFFEF4444).withValues(alpha: 0.10)
                          : (context.isDark
                                ? context.card
                                : const Color(0xFFF6F4F5)),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isFavorite
                            ? const Color(0xFFEF4444).withValues(alpha: 0.35)
                            : Colors.transparent,
                      ),
                    ),
                    child: Icon(
                      isFavorite
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      color: isFavorite
                          ? const Color(0xFFEF4444)
                          : context.foreground,
                      size: 22,
                    ),
                  ),
                ),
                const SizedBox(width: 10),

                // Add to Cart Button (Flexible, secondary outlined style)
                Expanded(
                  flex: 6,
                  child: OutlinedButton.icon(
                    onPressed: isOutOfStock
                        ? null
                        : () {
                            HapticFeedback.mediumImpact();
                            onAdd();
                          },
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      side: BorderSide(
                        color: isOutOfStock
                            ? context.border.withValues(alpha: 0.6)
                            : context.primary,
                        width: 1.4,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      backgroundColor: isOutOfStock
                          ? context.muted.withValues(alpha: 0.35)
                          : Colors.transparent,
                    ),
                    icon: Icon(
                      Icons.add_shopping_cart_rounded,
                      size: 17,
                      color: isOutOfStock
                          ? context.mutedForeground
                          : context.primary,
                    ),
                    label: Text(
                      isOutOfStock
                          ? 'غير متوفر'
                          : Tk.productDetailsAddToCart.tr,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: isOutOfStock
                            ? context.mutedForeground
                            : context.primary,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),

                // Buy Now Button (Flexible, primary solid style)
                Expanded(
                  flex: 5,
                  child: ElevatedButton.icon(
                    onPressed: isOutOfStock
                        ? null
                        : () {
                            HapticFeedback.heavyImpact();
                            onBuy();
                          },
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      backgroundColor: context.primary,
                      foregroundColor: context.primaryForeground,
                      disabledBackgroundColor: context.muted,
                      disabledForegroundColor: context.mutedForeground,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.flash_on_rounded, size: 18),
                    label: Text(
                      Tk.productDetailsBuyNow.tr,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/routing/app_nav.dart';
import 'package:rwnaqk_frontend/core/services/auth/providers/auth_session_providers.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/utils/app_money_utils.dart';
import 'package:rwnaqk_frontend/core/widgets/common/app_action_icon_button.dart';
import 'package:rwnaqk_frontend/core/widgets/common/app_section_header.dart';
import 'package:rwnaqk_frontend/core/widgets/dialogs/cart_added_dialog.dart';
import 'package:rwnaqk_frontend/core/widgets/dialogs/guest_auth_prompt_dialog.dart';
import 'package:rwnaqk_frontend/core/widgets/feedback/app_toast.dart';
import 'package:rwnaqk_frontend/modules/cart/providers/cart_providers.dart';
import 'package:rwnaqk_frontend/modules/checkout/widgets/product_card_image_section.dart';
import 'package:rwnaqk_frontend/modules/home/providers/home_providers.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_product_item.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/home_skeletons.dart';

class HomeTopProductsSection extends ConsumerWidget {
  final double itemWidth;
  final double height;

  const HomeTopProductsSection({
    super.key,
    this.itemWidth = 165,
    this.height = 280,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final topProducts = ref.watch(
      homeContentProvider.select((s) => s.topProducts),
    );
    final isLoading = ref.watch(
      homeContentProvider.select(
        (s) => s.isSectionLoading(HomeSection.topProducts),
      ),
    );
    final notifier = ref.read(homeContentProvider.notifier);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppSectionHeader(
          title: Tk.homeTopProducts.tr,
          actionText: topProducts.isNotEmpty ? Tk.homeSeeAll.tr : null,
          onActionTap: topProducts.isNotEmpty
              ? notifier.onSeeAllTopProducts
              : null,
        ),
        const SizedBox(height: 12),
        if (isLoading && topProducts.isEmpty)
          HomeTopProductsSkeleton(itemWidth: itemWidth, height: height)
        else if (topProducts.isNotEmpty)
          SizedBox(
            height: height,
            child: ListView.separated(
              clipBehavior: Clip.none,
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: topProducts.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, i) {
                return SizedBox(
                  width: itemWidth,
                  child: _RankedProductCard(
                    item: topProducts[i],
                    rank: i + 1,
                    onTap: () => notifier.openProduct(topProducts[i]),
                  ),
                );
              },
            ),
          )
        else
          HomeSectionEmptyWidget(
            message: 'لا توجد منتجات متصدرة حالياً',
            icon: Icons.leaderboard_outlined,
            height: 125,
            onRetry: () => notifier.retrySection(HomeSection.topProducts),
          ),
      ],
    );
  }
}

class _RankedProductCard extends ConsumerWidget {
  final HomeProductItem item;
  final int rank;
  final VoidCallback onTap;

  const _RankedProductCard({
    required this.item,
    required this.rank,
    required this.onTap,
  });

  void _addToCart(BuildContext context, WidgetRef ref) {
    final session = ref.read(authSessionProvider);
    if (!session.isAuthenticated || session.isGuest) {
      GuestAuthPromptDialog.show(
        context,
        returnRoute: AppNav.currentRoute,
        returnArgs: AppNav.currentArguments,
      );
      return;
    }
    if (item.hasVariation ||
        item.variations.length > 1 ||
        item.availableColors.isNotEmpty ||
        item.availableSizes.isNotEmpty) {
      onTap();
      return;
    }
    final cartNotifier = ref.read(cartProvider.notifier);
    final added = cartNotifier.addToCart(item);
    if (added) {
      CartAddedDialog.show(context);
    } else {
      final reason = cartNotifier.getAddToCartBlockedReason(item);
      if (reason != null) {
        AppToast.error(reason);
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasDiscount = item.hasDiscount;
    final originalPrice = item.price;
    final discountedPrice = item.salePrice;

    final brandName = item.brand.trim().isNotEmpty
        ? item.brand.tr
        : (item.material != null && item.material!.trim().isNotEmpty
              ? item.material!.tr
              : '');

    // Rank styling (number only)
    final isTop1 = rank == 1;
    final isTop2 = rank == 2;
    final isTop3 = rank == 3;

    final Color rankColor;
    final Color rankBgColor;
    final Color rankBorderColor;
    if (isTop1) {
      rankColor = BrandColors.gold;
      rankBgColor = Colors.black.withValues(alpha: 0.82);
      rankBorderColor = BrandColors.gold.withValues(alpha: 0.85);
    } else if (isTop2) {
      rankColor = const Color(0xFFE5E7EB);
      rankBgColor = Colors.black.withValues(alpha: 0.82);
      rankBorderColor = const Color(0xFFC0C0C0).withValues(alpha: 0.85);
    } else if (isTop3) {
      rankColor = const Color(0xFFF59E0B);
      rankBgColor = Colors.black.withValues(alpha: 0.82);
      rankBorderColor = const Color(0xFFCD7F32).withValues(alpha: 0.85);
    } else {
      rankColor = Colors.white;
      rankBgColor = context.primary.withValues(alpha: 0.92);
      rankBorderColor = Colors.white.withValues(alpha: 0.25);
    }
    final String rankLabel = '#$rank';

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final isBounded = constraints.hasBoundedHeight;
        final titleSize = w < 165 ? 12.0 : 13.0;
        final brandSize = w < 165 ? 9.5 : 10.5;
        final priceSize = w < 165 ? 13.0 : 14.0;
        final oldPriceSize = w < 165 ? 9.5 : 10.5;
        final cardPadding = w < 165 ? 8.0 : 10.0;

        const tightHeight = TextHeightBehavior(
          applyHeightToFirstAscent: false,
          applyHeightToLastDescent: false,
        );

        final titleWidget = Text(
          item.title.tr,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textHeightBehavior: tightHeight,
          style: TextStyle(
            fontSize: titleSize,
            fontWeight: FontWeight.w800,
            color: context.foreground,
            fontFamily: 'Cairo',
            height: 1.25,
          ),
        );

        final infoSection = Padding(
          padding: EdgeInsets.fromLTRB(cardPadding, 6, cardPadding, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: isBounded ? MainAxisSize.max : MainAxisSize.min,
            children: [
              if (brandName.isNotEmpty) ...[
                Text(
                  brandName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textHeightBehavior: tightHeight,
                  style: TextStyle(
                    fontSize: brandSize,
                    fontWeight: FontWeight.w700,
                    color: context.primary,
                    fontFamily: 'Cairo',
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 2),
              ],
              if (isBounded) Expanded(child: titleWidget) else titleWidget,
              SizedBox(height: isBounded ? 4 : 6),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          AppMoneyUtils.formatCurrency(discountedPrice),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: priceSize,
                            fontWeight: FontWeight.w900,
                            color: context.foreground,
                            fontFamily: 'Cairo',
                            height: 1.0,
                          ),
                        ),
                        if (hasDiscount) ...[
                          const SizedBox(height: 2),
                          Text(
                            AppMoneyUtils.formatCurrency(originalPrice),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: oldPriceSize,
                              fontWeight: FontWeight.w600,
                              color: context.mutedForeground,
                              decoration: TextDecoration.lineThrough,
                              fontFamily: 'Cairo',
                              height: 1.0,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  AppActionIconButton(
                    icon: Icons.shopping_bag_outlined,
                    onTap: () => _addToCart(context, ref),
                    size: 28,
                    iconSize: 14,
                    backgroundColor: context.primary,
                    iconColor: Colors.white,
                    borderColor: Colors.transparent,
                    radius: 8,
                  ),
                ],
              ),
            ],
          ),
        );

        return Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: context.card,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isTop1
                      ? BrandColors.gold.withValues(
                          alpha: context.isDark ? 0.60 : 0.80,
                        )
                      : context.border.withValues(alpha: 0.35),
                  width: isTop1 ? 1.5 : 1.0,
                ),
                boxShadow: [
                  BoxShadow(
                    color: isTop1
                        ? BrandColors.gold.withValues(
                            alpha: context.isDark ? 0.20 : 0.12,
                          )
                        : context.shadow.withValues(
                            alpha: context.isDark ? 0.16 : 0.05,
                          ),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Stack(
                    children: [
                      ProductCardImageSection(
                        item: item,
                        imageUrl: item.imageUrl,
                        radius: 16,
                      ),
                      PositionedDirectional(
                        bottom: 6,
                        start: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: rankBgColor,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: rankBorderColor,
                              width: 1.0,
                            ),
                          ),
                          child: Text(
                            rankLabel,
                            style: TextStyle(
                              color: rankColor,
                              fontWeight: FontWeight.w900,
                              fontSize: 10.5,
                              fontFamily: 'Cairo',
                              height: 1.0,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (isBounded) Expanded(child: infoSection) else infoSection,
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

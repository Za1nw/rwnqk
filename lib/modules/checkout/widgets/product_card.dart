import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/routing/app_nav.dart';
import 'package:rwnaqk_frontend/core/services/auth/providers/auth_session_providers.dart';
import 'package:rwnaqk_frontend/core/utils/app_money_utils.dart';
import 'package:rwnaqk_frontend/core/widgets/common/app_action_icon_button.dart';
import 'package:rwnaqk_frontend/core/widgets/dialogs/cart_added_dialog.dart';
import 'package:rwnaqk_frontend/core/widgets/dialogs/guest_auth_prompt_dialog.dart';
import 'package:rwnaqk_frontend/modules/cart/providers/cart_providers.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_product_item.dart';

import 'product_card_image_section.dart';

class ProductCard extends ConsumerWidget {
  final HomeProductItem item;
  final ValueChanged<HomeProductItem> onTap;
  final double radius;
  final bool showAddToCart;

  const ProductCard({
    super.key,
    required this.item,
    required this.onTap,
    this.radius = 16,
    this.showAddToCart = true,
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
      onTap(item);
      return;
    }
    final added = ref.read(cartProvider.notifier).addToCart(item);
    if (added) {
      CartAddedDialog.show(context);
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

    return LayoutBuilder(
      builder: (context, c) {
        final w = c.maxWidth;
        final isBounded = c.hasBoundedHeight;

        final titleSize = w < 165 ? 12.0 : 13.0;
        final brandSize = w < 165 ? 9.5 : 10.5;
        final priceSize = w < 165 ? 13.0 : 14.0;
        final oldPriceSize = w < 165 ? 9.5 : 10.5;
        final cardPadding = w < 165 ? 8.0 : 10.0;
        final titleMaxLines = 2;

        return Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(radius),
            onTap: () => onTap(item),
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: context.card,
                borderRadius: BorderRadius.circular(radius),
                border: Border.all(
                  color: context.border,
                  width: 1,
                ),
                boxShadow: context.isDark
                    ? const []
                    : [
                        BoxShadow(
                          color: context.shadow.withValues(alpha: 0.04),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. Image Section (with Discount ribbon & Wishlist button)
                  ProductCardImageSection(
                    item: item,
                    imageUrl: item.imageUrl,
                    radius: radius,
                  ),

                  // 2. Info Section (Brand, Title, Price, Add to Cart)
                  if (isBounded)
                    Expanded(
                      child: _buildInfoSection(
                        context: context,
                        ref: ref,
                        isBounded: true,
                        cardPadding: cardPadding,
                        brandName: brandName,
                        brandSize: brandSize,
                        titleSize: titleSize,
                        titleMaxLines: titleMaxLines,
                        priceSize: priceSize,
                        oldPriceSize: oldPriceSize,
                        discountedPrice: discountedPrice,
                        originalPrice: originalPrice,
                        hasDiscount: hasDiscount,
                      ),
                    )
                  else
                    _buildInfoSection(
                      context: context,
                      ref: ref,
                      isBounded: false,
                      cardPadding: cardPadding,
                      brandName: brandName,
                      brandSize: brandSize,
                      titleSize: titleSize,
                      titleMaxLines: titleMaxLines,
                      priceSize: priceSize,
                      oldPriceSize: oldPriceSize,
                      discountedPrice: discountedPrice,
                      originalPrice: originalPrice,
                      hasDiscount: hasDiscount,
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildInfoSection({
    required BuildContext context,
    required WidgetRef ref,
    required bool isBounded,
    required double cardPadding,
    required String brandName,
    required double brandSize,
    required double titleSize,
    required int titleMaxLines,
    required double priceSize,
    required double oldPriceSize,
    required double discountedPrice,
    required double originalPrice,
    required bool hasDiscount,
  }) {
    const tightHeight = TextHeightBehavior(
      applyHeightToFirstAscent: false,
      applyHeightToLastDescent: false,
    );

    final titleWidget = Text(
      item.title.tr,
      maxLines: titleMaxLines,
      overflow: TextOverflow.ellipsis,
      textHeightBehavior: tightHeight,
      style: TextStyle(
        color: context.foreground,
        fontWeight: FontWeight.w800,
        fontSize: titleSize,
        fontFamily: 'Cairo',
        height: 1.25,
      ),
    );

    return Padding(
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
                color: context.primary,
                fontWeight: FontWeight.w700,
                fontSize: brandSize,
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
                      textHeightBehavior: tightHeight,
                      style: TextStyle(
                        color: context.primary,
                        fontWeight: FontWeight.w900,
                        fontSize: priceSize,
                        fontFamily: 'Cairo',
                        height: 1.1,
                      ),
                    ),
                    if (hasDiscount) ...[
                      const SizedBox(height: 1),
                      Text(
                        AppMoneyUtils.formatCurrency(originalPrice),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textHeightBehavior: tightHeight,
                        style: TextStyle(
                          color: context.mutedForeground,
                          decoration: TextDecoration.lineThrough,
                          fontSize: oldPriceSize,
                          fontWeight: FontWeight.w600,
                          fontFamily: 'Cairo',
                          height: 1.1,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (showAddToCart)
                AppActionIconButton(
                  icon: item.isOutOfStock
                      ? Icons.remove_shopping_cart_outlined
                      : Icons.add_shopping_cart_rounded,
                  onTap: item.isOutOfStock
                      ? null
                      : () => _addToCart(context, ref),
                  size: 30,
                  iconSize: 15,
                  backgroundColor: item.isOutOfStock
                      ? context.muted
                      : context.primary,
                  iconColor: item.isOutOfStock
                      ? context.mutedForeground
                      : context.primaryForeground,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

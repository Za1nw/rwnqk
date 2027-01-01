import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/routing/app_nav.dart';
import 'package:rwnaqk_frontend/core/services/auth/providers/auth_session_providers.dart';
import 'package:rwnaqk_frontend/core/utils/app_money_utils.dart';
import 'package:rwnaqk_frontend/core/widgets/dialogs/cart_added_dialog.dart';
import 'package:rwnaqk_frontend/core/widgets/dialogs/guest_auth_prompt_dialog.dart';
import 'package:rwnaqk_frontend/core/widgets/feedback/app_toast.dart';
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
    this.radius = 14,
    this.showAddToCart = true,
  });

  /// Unified height calculator for both horizontal lists and multi-column grids,
  /// ensuring uniform card heights and graceful text-scale adaptation without overflow.
  static double preferredHeightForWidth(
    double tileWidth, {
    double textScale = 1.0,
  }) {
    final clampedScale = textScale.clamp(1.0, 1.45);
    final imageHeight =
        (tileWidth - 1.6) / ProductCardImageSection.defaultAspectRatio;
    final baseInfoHeight = tileWidth < 160 ? 120.0 : 124.0;
    final scaledExtra = (clampedScale - 1.0) * 58.0;
    return imageHeight + baseInfoHeight + scaledExtra;
  }

  void _addToCart(BuildContext context, WidgetRef ref) {
    HapticFeedback.lightImpact();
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
    final isDark = context.isDark;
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
        final isCompact = w < 160;

        final titleSize = isCompact ? 13.0 : 13.5;
        final brandSize = isCompact ? 10.5 : 11.0;
        final priceSize = isCompact ? 15.0 : 16.0;
        final oldPriceSize = isCompact ? 10.5 : 11.0;
        final cardPadding = isCompact ? 9.0 : 10.0;

        final cardSurface = isDark ? context.card : context.background;

        return Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(radius),
            onTap: () => onTap(item),
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: cardSurface,
                borderRadius: BorderRadius.circular(radius),
                border: Border.all(
                  color: context.border.withValues(alpha: isDark ? 0.50 : 0.55),
                  width: 0.8,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. Product Image Showcase (Primary Visual Focus)
                  ProductCardImageSection(
                    item: item,
                    imageUrl: item.imageUrl,
                    radius: radius,
                  ),

                  // 2. Clean Compact Information Block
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
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: context.foreground,
        fontWeight: FontWeight.w600,
        fontSize: titleSize,
        fontFamily: 'Cairo',
        height: 1.28,
      ),
    );

    return Padding(
      padding: EdgeInsets.fromLTRB(cardPadding, 8, cardPadding, 9),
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
                color: context.mutedForeground,
                fontWeight: FontWeight.w500,
                fontSize: brandSize,
                fontFamily: 'Cairo',
                height: 1.15,
              ),
            ),
            const SizedBox(height: 2),
          ],
          if (isBounded)
            Expanded(
              child: Align(
                alignment: AlignmentDirectional.topStart,
                child: titleWidget,
              ),
            )
          else
            titleWidget,
          SizedBox(height: isBounded ? 4 : 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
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
                        fontWeight: FontWeight.w800,
                        fontSize: priceSize,
                        fontFamily: 'Cairo',
                        height: 1.12,
                        fontFeatures: const [FontFeature.tabularFigures()],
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
                          fontWeight: FontWeight.w500,
                          fontFamily: 'Cairo',
                          height: 1.1,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (showAddToCart) ...[
                const SizedBox(width: 6),
                _CompactAddToCartButton(
                  isOutOfStock: item.isOutOfStock,
                  onTap: item.isOutOfStock
                      ? null
                      : () => _addToCart(context, ref),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _CompactAddToCartButton extends StatefulWidget {
  final bool isOutOfStock;
  final VoidCallback? onTap;

  const _CompactAddToCartButton({
    required this.isOutOfStock,
    required this.onTap,
  });

  @override
  State<_CompactAddToCartButton> createState() =>
      _CompactAddToCartButtonState();
}

class _CompactAddToCartButtonState extends State<_CompactAddToCartButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final bg = widget.isOutOfStock ? context.muted : context.primary;
    final fg = widget.isOutOfStock
        ? context.mutedForeground
        : context.primaryForeground;

    return Semantics(
      button: true,
      enabled: !widget.isOutOfStock,
      label: widget.isOutOfStock ? 'غير متوفر' : 'إضافة إلى السلة',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: widget.onTap == null
            ? null
            : (_) => setState(() => _pressed = true),
        onTapUp: widget.onTap == null
            ? null
            : (_) => setState(() => _pressed = false),
        onTapCancel: widget.onTap == null
            ? null
            : () => setState(() => _pressed = false),
        onTap: widget.onTap,
        child: Padding(
          padding: const EdgeInsetsDirectional.only(start: 4, top: 2),
          child: AnimatedScale(
            scale: (!reduceMotion && _pressed) ? 0.92 : 1.0,
            duration: const Duration(milliseconds: 120),
            curve: Curves.easeOutCubic,
            child: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(10),
              ),
              alignment: Alignment.center,
              child: Icon(
                widget.isOutOfStock
                    ? Icons.remove_shopping_cart_outlined
                    : Icons.add_shopping_cart_rounded,
                size: 16,
                color: fg,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

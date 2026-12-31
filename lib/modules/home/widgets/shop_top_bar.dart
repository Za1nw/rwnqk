import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/constants/app_dimensions.dart';

class ShopTopBar extends StatelessWidget {
  final String title;
  final String searchHint;

  final TextEditingController controller;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  final VoidCallback? onTapField;
  final VoidCallback? onBack;
  final bool showBackButton;
  final EdgeInsetsGeometry padding;

  /// Enable full store brand header (Logo + Location + Notifications/Wishlist/Cart)
  final bool showBrandHeader;
  final String? locationText;
  final VoidCallback? onLocationTap;
  final VoidCallback? onNotifications;
  final int unreadNotificationsCount;
  final VoidCallback? onWishlist;
  final int wishlistCount;
  final VoidCallback? onCart;
  final int cartCount;

  const ShopTopBar({
    super.key,
    required this.title,
    required this.searchHint,
    required this.controller,
    this.onChanged,
    this.onSubmitted,
    this.onTapField,
    this.onBack,
    this.showBackButton = true,
    this.padding = EdgeInsets.zero,
    this.showBrandHeader = false,
    this.locationText,
    this.onLocationTap,
    this.onNotifications,
    this.unreadNotificationsCount = 0,
    this.onWishlist,
    this.wishlistCount = 0,
    this.onCart,
    this.cartCount = 0,
  });

  @override
  Widget build(BuildContext context) {
    if (!showBrandHeader) {
      final canPop =
          showBackButton && (onBack != null || Navigator.of(context).canPop());
      final neutralFill = Color.lerp(
        context.background,
        context.foreground,
        context.isDark ? 0.08 : 0.045,
      )!;

      return Padding(
        padding: padding,
        child: SizedBox(
          height: 46,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (canPop) ...[
                Material(
                  color: neutralFill,
                  borderRadius: BorderRadius.circular(AppDimensions.radius12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(AppDimensions.radius12),
                    onTap: onBack ?? () => Navigator.of(context).maybePop(),
                    child: SizedBox(
                      width: 44,
                      height: 46,
                      child: Icon(
                        Icons.arrow_back_ios_new_rounded,
                        size: 18,
                        color: context.foreground,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
              ] else if (title.trim().isNotEmpty) ...[
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.start,
                  style: TextStyle(
                    color: context.foreground,
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                    fontFamily: 'Cairo',
                    height: 1.0,
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: _SearchPill(
                  controller: controller,
                  hint: searchHint,
                  onChanged: onChanged,
                  onSubmitted: onSubmitted,
                  onTapField: onTapField,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final hasLocation = locationText != null && locationText!.trim().isNotEmpty;

    return Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Row 1: Compact Brand Logo + Frameless Modern Action Icons
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 40),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Image.asset(
                  context.isDark
                      ? 'assets/logos/dark/Primary Logo.png'
                      : 'assets/logos/light/Primary Logo.png',
                  height: 30,
                  fit: BoxFit.contain,
                  alignment: AlignmentDirectional.centerStart,
                  errorBuilder: (_, _, _) => Text(
                    'رَوْنَقُك',
                    style: TextStyle(
                      color: context.primary,
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                      fontFamily: 'Cairo',
                      height: 1.05,
                    ),
                  ),
                ),
                const Spacer(),
                if (onWishlist != null)
                  _HeaderBadgeIconButton(
                    icon: Icons.favorite_border_rounded,
                    onTap: onWishlist!,
                    badgeCount: wishlistCount,
                  ),
                if (onNotifications != null)
                  _HeaderBadgeIconButton(
                    icon: Icons.notifications_none_rounded,
                    onTap: onNotifications!,
                    badgeCount: unreadNotificationsCount,
                  ),
                if (onCart != null)
                  _HeaderBadgeIconButton(
                    icon: Icons.shopping_bag_outlined,
                    onTap: onCart!,
                    badgeCount: cartCount,
                  ),
              ],
            ),
          ),

          // Compact Delivery Location Strip
          if (hasLocation) ...[
            const SizedBox(height: 2),
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: onLocationTap,
                borderRadius: BorderRadius.circular(AppDimensions.radius8),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 28),
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(
                      top: 2,
                      bottom: 2,
                      end: 6,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.location_on_outlined,
                          size: 14,
                          color: context.primary,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            locationText!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: context.mutedForeground,
                              fontFamily: 'Cairo',
                              height: 1.25,
                            ),
                          ),
                        ),
                        const SizedBox(width: 2),
                        Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 15,
                          color: context.mutedForeground,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],

          const SizedBox(height: 8),

          // Row 2: Modern Neutral Search Bar (46dp)
          _SearchPill(
            controller: controller,
            hint: searchHint,
            onChanged: onChanged,
            onSubmitted: onSubmitted,
            onTapField: onTapField,
          ),
        ],
      ),
    );
  }
}

class _HeaderBadgeIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final int badgeCount;

  const _HeaderBadgeIconButton({
    required this.icon,
    required this.onTap,
    this.badgeCount = 0,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppDimensions.radiusFull),
        child: SizedBox(
          width: 42,
          height: 40,
          child: Center(
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(icon, size: 22, color: context.foreground),
                if (badgeCount > 0)
                  PositionedDirectional(
                    top: -5,
                    end: -6,
                    child: Container(
                      constraints: const BoxConstraints(
                        minWidth: 16,
                        minHeight: 16,
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      decoration: BoxDecoration(
                        color: context.primary,
                        borderRadius: BorderRadius.circular(
                          AppDimensions.radiusFull,
                        ),
                        border: Border.all(
                          color: context.background,
                          width: 1.5,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        badgeCount > 99 ? '99+' : '$badgeCount',
                        style: TextStyle(
                          color: context.primaryForeground,
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          fontFamily: 'Cairo',
                          height: 1.05,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SearchPill extends StatefulWidget {
  final TextEditingController controller;
  final String hint;

  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  final VoidCallback? onTapField;

  const _SearchPill({
    required this.controller,
    required this.hint,
    this.onChanged,
    this.onSubmitted,
    this.onTapField,
  });

  @override
  State<_SearchPill> createState() => _SearchPillState();
}

class _SearchPillState extends State<_SearchPill> {
  final FocusNode _focusNode = FocusNode();
  bool _hasFocus = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onFocusChange);
  }

  void _onFocusChange() {
    if (mounted && _hasFocus != _focusNode.hasFocus) {
      setState(() => _hasFocus = _focusNode.hasFocus);
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChange);
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final isInteractive = widget.onTapField == null;
    final activeBorder = _hasFocus && isInteractive;

    final neutralSurface = Color.lerp(
      context.background,
      context.foreground,
      isDark ? 0.08 : 0.045,
    )!;

    final borderColor = activeBorder
        ? context.primary
        : context.border.withValues(alpha: isDark ? 0.35 : 0.25);

    final pill = AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOutCubic,
      height: 46,
      decoration: BoxDecoration(
        color: neutralSurface,
        borderRadius: BorderRadius.circular(AppDimensions.radius12),
        border: Border.all(color: borderColor, width: activeBorder ? 1.2 : 0.8),
      ),
      padding: const EdgeInsetsDirectional.only(start: 14, end: 6),
      child: Row(
        children: [
          Icon(
            Icons.search_rounded,
            size: 20,
            color: activeBorder ? context.primary : context.mutedForeground,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: AbsorbPointer(
              absorbing: !isInteractive,
              child: TextField(
                controller: widget.controller,
                focusNode: isInteractive ? _focusNode : null,
                onChanged: widget.onChanged,
                onSubmitted: widget.onSubmitted,
                textAlign: TextAlign.start,
                cursorColor: context.primary,
                textInputAction: TextInputAction.search,
                style: TextStyle(
                  color: context.foreground,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  fontFamily: 'Cairo',
                ),
                decoration: InputDecoration(
                  filled: false,
                  hintText: widget.hint,
                  hintStyle: TextStyle(
                    color: context.mutedForeground,
                    fontSize: 13,
                    fontWeight: FontWeight.w400,
                    fontFamily: 'Cairo',
                  ),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  disabledBorder: InputBorder.none,
                  errorBorder: InputBorder.none,
                  focusedErrorBorder: InputBorder.none,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 10),
                ),
              ),
            ),
          ),
          if (isInteractive)
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: widget.controller,
              builder: (context, value, _) {
                final hasText = value.text.trim().isNotEmpty;
                if (!hasText) return const SizedBox(width: 6);
                return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(
                          AppDimensions.radiusFull,
                        ),
                        onTap: () {
                          widget.controller.clear();
                          widget.onChanged?.call('');
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(6),
                          child: Icon(
                            Icons.close_rounded,
                            size: 18,
                            color: context.mutedForeground,
                          ),
                        ),
                      ),
                    ),
                    if (widget.onSubmitted != null) ...[
                      const SizedBox(width: 2),
                      Material(
                        color: context.primary,
                        borderRadius: BorderRadius.circular(10),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () =>
                              widget.onSubmitted?.call(widget.controller.text),
                          child: SizedBox(
                            width: 34,
                            height: 34,
                            child: Icon(
                              Icons.arrow_forward_rounded,
                              size: 17,
                              color: context.primaryForeground,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                );
              },
            )
          else
            const SizedBox(width: 6),
        ],
      ),
    );

    if (!isInteractive) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTapField,
        child: pill,
      );
    }

    return pill;
  }
}

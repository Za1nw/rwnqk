import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/constants/app_dimensions.dart';
import 'package:rwnaqk_frontend/core/widgets/common/app_action_icon_button.dart';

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

  /// Enable full store brand header (Logo + Location + Notifications/Cart)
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
      return Padding(
        padding: padding,
        child: SizedBox(
          height: 48,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (canPop) ...[
                Material(
                  color: context.card,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppDimensions.radius12),
                    side: BorderSide(color: context.border),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(AppDimensions.radius12),
                    onTap: onBack ?? () => Navigator.of(context).maybePop(),
                    child: SizedBox(
                      width: 46,
                      height: 48,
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
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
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

    // Full Standard E-Commerce Store Top Header
    return Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Row 1: Brand, Location & Quick Actions
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Image.asset(
                      context.isDark
                          ? 'assets/logos/dark/Primary Logo.png'
                          : 'assets/logos/light/Primary Logo.png',
                      height: 40,
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => Text(
                        'رَوْنَقُك',
                        style: TextStyle(
                          color: context.primary,
                          fontSize: 23,
                          fontWeight: FontWeight.w900,
                          fontFamily: 'Cairo',
                          height: 1.05,
                        ),
                      ),
                    ),
                    if (locationText != null && locationText!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      InkWell(
                        onTap: onLocationTap,
                        borderRadius: BorderRadius.circular(
                          AppDimensions.radius8,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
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
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: context.mutedForeground,
                                    fontFamily: 'Cairo',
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
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 10),
              if (onNotifications != null)
                _HeaderBadgeIconButton(
                  icon: Icons.notifications_none_rounded,
                  onTap: onNotifications!,
                  badgeCount: unreadNotificationsCount,
                ),
              if (onWishlist != null) ...[
                const SizedBox(width: 8),
                _HeaderBadgeIconButton(
                  icon: Icons.favorite_border_rounded,
                  onTap: onWishlist!,
                  badgeCount: wishlistCount,
                ),
              ],
              if (onCart != null) ...[
                const SizedBox(width: 8),
                _HeaderBadgeIconButton(
                  icon: Icons.shopping_bag_outlined,
                  onTap: onCart!,
                  badgeCount: cartCount,
                ),
              ],
            ],
          ),

          const SizedBox(height: 10),

          // Row 2: Unified Search Bar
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
    return Stack(
      clipBehavior: Clip.none,
      children: [
        AppActionIconButton(
          icon: icon,
          onTap: onTap,
          size: 40,
          iconSize: 20,
          backgroundColor: context.card,
          borderColor: context.border.withValues(alpha: 0.7),
          iconColor: context.foreground,
        ),
        if (badgeCount > 0)
          PositionedDirectional(
            top: -3,
            end: -3,
            child: Container(
              constraints: const BoxConstraints(minWidth: 17, minHeight: 17),
              padding: const EdgeInsets.symmetric(horizontal: 4),
              decoration: BoxDecoration(
                color: context.primary,
                borderRadius: BorderRadius.circular(AppDimensions.radiusFull),
              ),
              alignment: Alignment.center,
              child: Text(
                badgeCount > 99 ? '99+' : '$badgeCount',
                style: TextStyle(
                  color: context.primaryForeground,
                  fontSize: 9.5,
                  fontWeight: FontWeight.w700,
                  height: 1.1,
                ),
              ),
            ),
          ),
      ],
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

    final surfaceColor = isInteractive
        ? (isDark ? context.card : context.background)
        : (isDark ? context.card : context.muted.withValues(alpha: 0.75));

    final borderColor = activeBorder
        ? context.primary
        : context.border.withValues(alpha: isDark ? 0.8 : 0.95);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      height: 48,
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(AppDimensions.radius12),
        border: Border.all(color: borderColor, width: activeBorder ? 1.5 : 1.0),
        boxShadow: activeBorder
            ? [
                BoxShadow(
                  color: context.primary.withValues(
                    alpha: isDark ? 0.18 : 0.10,
                  ),
                  blurRadius: 12,
                  offset: const Offset(0, 3),
                ),
              ]
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.16 : 0.03),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
      ),
      padding: const EdgeInsetsDirectional.only(start: 12, end: 6),
      child: Row(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: activeBorder
                  ? context.primary.withValues(alpha: 0.12)
                  : context.primary.withValues(alpha: isDark ? 0.12 : 0.07),
              borderRadius: BorderRadius.circular(AppDimensions.radius8),
            ),
            child: Icon(Icons.search_rounded, size: 18, color: context.primary),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.onTapField,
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
                    fontWeight: FontWeight.w600,
                    fontFamily: 'Cairo',
                  ),
                  decoration: InputDecoration(
                    filled: false,
                    hintText: widget.hint,
                    hintStyle: TextStyle(
                      color: context.mutedForeground,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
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
                        borderRadius: BorderRadius.circular(
                          AppDimensions.radius8,
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(
                            AppDimensions.radius8,
                          ),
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
  }
}

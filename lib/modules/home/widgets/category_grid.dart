import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/constants/app_dimensions.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/widgets/app_network_image.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_category_item.dart';

class CategoryGrid extends StatelessWidget {
  final List<HomeCategoryItem> items;
  final ValueChanged<HomeCategoryItem> onTap;
  final bool showCount;
  final double spacing;
  final double itemAspectRatio;
  final int maxCrossAxisCount;

  const CategoryGrid({
    super.key,
    required this.items,
    required this.onTap,
    this.showCount = true,
    this.spacing = 12,
    this.itemAspectRatio = 1.15,
    this.maxCrossAxisCount = 4,
  });

  IconData _categoryIcon(String nameKey) {
    final lower = nameKey.toLowerCase();
    if (lower.contains('نساء') ||
        lower.contains('نسائ') ||
        lower.contains('women')) {
      return Icons.woman_rounded;
    }
    if (lower.contains('رجال') ||
        lower.contains('رجالي') ||
        lower.contains('men')) {
      return Icons.man_rounded;
    }
    if (lower.contains('منزل') ||
        lower.contains('أثاث') ||
        lower.contains('اثاث') ||
        lower.contains('home') ||
        lower.contains('furniture')) {
      return Icons.chair_rounded;
    }
    if (lower.contains('مطبخ') ||
        lower.contains('طهي') ||
        lower.contains('kitchen')) {
      return Icons.soup_kitchen_rounded;
    }
    if (lower.contains('ساعات') ||
        lower.contains('ساعة') ||
        lower.contains('watch')) {
      return Icons.watch_rounded;
    }
    if (lower.contains('cloth') ||
        lower.contains('ملابس') ||
        lower.contains('فساتين') ||
        lower.contains('قمصان')) {
      return Icons.checkroom_rounded;
    }
    if (lower.contains('shoe') ||
        lower.contains('أحذية') ||
        lower.contains('احذية')) {
      return Icons.hiking_rounded;
    }
    if (lower.contains('bag') ||
        lower.contains('حقائب') ||
        lower.contains('شنط') ||
        lower.contains('محافظ')) {
      return Icons.shopping_bag_rounded;
    }
    if (lower.contains('lingerie')) {
      return Icons.favorite_rounded;
    }
    if (lower.contains('perfume') ||
        lower.contains('عطور') ||
        lower.contains('عطر')) {
      return Icons.local_florist_rounded;
    }
    if (lower.contains('jewel') ||
        lower.contains('access') ||
        lower.contains('إكسسوار') ||
        lower.contains('اكسسوار')) {
      return Icons.diamond_rounded;
    }
    return Icons.category_rounded;
  }

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();

    final textScale = MediaQuery.textScalerOf(context)
        .scale(1.0)
        .clamp(1.0, 1.5);

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final isLarge = w >= 900;
        final isMedium = w >= 600;
        final boxSize = isLarge ? 76.0 : (isMedium ? 70.0 : 64.0);
        final itemWidth = isLarge ? 92.0 : (isMedium ? 84.0 : 76.0);
        final itemSpacing = isLarge ? 16.0 : (isMedium ? 14.0 : 12.0);
        final listHeight = boxSize + 8.0 + (34.0 * textScale);

        return SizedBox(
          height: listHeight,
          child: ListView.separated(
            clipBehavior: Clip.none,
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: items.length,
            separatorBuilder: (_, _) => SizedBox(width: itemSpacing),
            itemBuilder: (context, i) {
              final item = items[i];
              final icon = _categoryIcon(item.name);

              return _CategoryTile(
                item: item,
                icon: icon,
                onTap: () => onTap(item),
                itemWidth: itemWidth,
                boxSize: boxSize,
              );
            },
          ),
        );
      },
    );
  }
}

class _CategoryTile extends StatefulWidget {
  final HomeCategoryItem item;
  final IconData icon;
  final VoidCallback onTap;
  final double itemWidth;
  final double boxSize;

  const _CategoryTile({
    required this.item,
    required this.icon,
    required this.onTap,
    required this.itemWidth,
    required this.boxSize,
  });

  @override
  State<_CategoryTile> createState() => _CategoryTileState();
}

class _CategoryTileState extends State<_CategoryTile> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final neutralSurface = Color.lerp(
      context.background,
      context.foreground,
      isDark ? 0.07 : 0.038,
    )!;
    final radius = BorderRadius.circular(AppDimensions.radius16);

    final hasValidImage =
        widget.item.imageUrls.isNotEmpty &&
        widget.item.imageUrls.first.isNotEmpty &&
        !widget.item.imageUrls.first.contains('defaults/category.png');

    return Semantics(
      button: true,
      label: widget.item.name.tr,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: (!reduceMotion && _pressed) ? 0.96 : 1.0,
          duration: const Duration(milliseconds: 130),
          curve: Curves.easeOutCubic,
          child: SizedBox(
            width: widget.itemWidth,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Unified Soft-Rounded Image Frame
                Container(
                  width: widget.boxSize,
                  height: widget.boxSize,
                  decoration: BoxDecoration(
                    color: neutralSurface,
                    borderRadius: radius,
                    border: Border.all(
                      color: context.border.withValues(
                        alpha: isDark ? 0.45 : 0.40,
                      ),
                      width: 0.8,
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: radius,
                    child: hasValidImage
                        ? AppNetworkImage(
                            url: widget.item.imageUrls.first,
                            fit: BoxFit.cover,
                            backgroundColor: neutralSurface,
                            errorWidget: Center(
                              child: Icon(
                                widget.icon,
                                size: 24,
                                color: context.primary.withValues(alpha: 0.85),
                              ),
                            ),
                          )
                        : Center(
                            child: Icon(
                              widget.icon,
                              size: 24,
                              color: context.primary.withValues(alpha: 0.85),
                            ),
                          ),
                  ),
                ),

                const SizedBox(height: 7),

                // Category Title (Supports up to 2 lines cleanly)
                Text(
                  widget.item.name.tr,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: context.foreground,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                    fontFamily: 'Cairo',
                    height: 1.22,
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

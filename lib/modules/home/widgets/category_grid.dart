import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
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

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final isLarge = w >= 900;
        final isMedium = w >= 600;
        final circleSize = isLarge ? 74.0 : (isMedium ? 68.0 : 60.0);
        final pillWidth = isLarge ? 90.0 : (isMedium ? 82.0 : 72.0);
        final itemSpacing = isLarge ? 18.0 : (isMedium ? 16.0 : 14.0);
        final listHeight = circleSize + 40.0;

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

              return _CategoryPill(
                item: item,
                icon: icon,
                onTap: () => onTap(item),
                index: i,
                pillWidth: pillWidth,
                circleSize: circleSize,
              );
            },
          ),
        );
      },
    );
  }
}

class _CategoryPill extends StatefulWidget {
  final HomeCategoryItem item;
  final IconData icon;
  final VoidCallback onTap;
  final int index;
  final double pillWidth;
  final double circleSize;

  const _CategoryPill({
    required this.item,
    required this.icon,
    required this.onTap,
    required this.index,
    required this.pillWidth,
    required this.circleSize,
  });

  @override
  State<_CategoryPill> createState() => _CategoryPillState();
}

class _CategoryPillState extends State<_CategoryPill> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final isFirst = widget.index == 0;
    final primaryColor = context.primary;

    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? 0.94 : 1.0,
        duration: const Duration(milliseconds: 140),
        child: SizedBox(
          width: widget.pillWidth,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Circular / Squircle Icon Card
              Container(
                width: widget.circleSize,
                height: widget.circleSize,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: isFirst && !context.isDark
                      ? BrandGradients.royalBurgundy
                      : LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            context.card,
                            context.card.withValues(alpha: 0.8),
                          ],
                        ),
                  border: Border.all(
                    color: isFirst
                        ? context.accent.withValues(
                            alpha: context.isDark ? 0.35 : 0.5,
                          )
                        : context.border.withValues(alpha: 0.45),
                    width: isFirst ? 1.5 : 1.0,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: isFirst && !context.isDark
                          ? BrandColors.burgundy.withValues(alpha: 0.25)
                          : context.shadow.withValues(
                              alpha: context.isDark ? 0.12 : 0.05,
                            ),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: ClipOval(
                  child:
                      widget.item.imageUrls.isNotEmpty &&
                          widget.item.imageUrls.first.isNotEmpty &&
                          !widget.item.imageUrls.first.contains(
                            'defaults/category.png',
                          )
                      ? AppNetworkImage(
                          url: widget.item.imageUrls.first,
                          fit: BoxFit.cover,
                          errorWidget: Center(
                            child: Icon(
                              widget.icon,
                              size: 26,
                              color: isFirst && !context.isDark
                                  ? Colors.white
                                  : primaryColor,
                            ),
                          ),
                        )
                      : Center(
                          child: Icon(
                            widget.icon,
                            size: 26,
                            color: isFirst && !context.isDark
                                ? Colors.white
                                : primaryColor,
                          ),
                        ),
                ),
              ),

              const SizedBox(height: 8),

              // Category Label
              Text(
                widget.item.name.tr,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: isFirst ? context.foreground : context.mutedForeground,
                  fontWeight: isFirst ? FontWeight.w900 : FontWeight.w700,
                  fontSize: 12,
                  fontFamily: 'Cairo',
                  height: 1.1,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/modules/catalog/controllers/products_listing_service.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/app_filter_button.dart';

/// شريط أدوات مدمج ومتوازن يضم عدد المنتجات، زر الترتيب، وزر التصفية.
class ListingControlsBar extends StatelessWidget {
  final int count;
  final bool isLoading;
  final ListingSort sort;
  final int filterCount;
  final String? contextLabel;
  final VoidCallback onSortTap;
  final VoidCallback onFilterTap;

  const ListingControlsBar({
    super.key,
    required this.count,
    required this.isLoading,
    required this.sort,
    required this.filterCount,
    this.contextLabel,
    required this.onSortTap,
    required this.onFilterTap,
  });

  static String sortLabel(ListingSort sort) {
    switch (sort) {
      case ListingSort.newest:
        return 'الأحدث';
      case ListingSort.popular:
        return 'الأكثر طلباً';
      case ListingSort.rating:
        return 'الأعلى تقييماً';
      case ListingSort.priceLow:
        return 'الأقل سعراً';
      case ListingSort.priceHigh:
        return 'الأعلى سعراً';
      case ListingSort.discountHigh:
        return 'الأعلى خصماً';
      case ListingSort.relevance:
        return 'الأكثر صلة';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (contextLabel != null && contextLabel!.trim().isNotEmpty)
                  Text(
                    contextLabel!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: context.primary,
                      fontWeight: FontWeight.w700,
                      fontSize: 11.5,
                    ),
                  ),
                Text(
                  isLoading ? 'جارٍ التحميل...' : '$count منتج',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: context.mutedForeground,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          Material(
            color: context.card,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: context.border.withValues(alpha: 0.75)),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: onSortTap,
              child: SizedBox(
                height: 36,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.swap_vert_rounded,
                        size: 17,
                        color: context.primary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        sortLabel(sort),
                        style: TextStyle(
                          color: context.foreground,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          AppFilterButton(
            size: 36,
            onTap: onFilterTap,
            activeCount: filterCount,
          ),
        ],
      ),
    );
  }
}

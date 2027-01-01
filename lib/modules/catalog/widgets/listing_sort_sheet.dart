import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/modules/catalog/controllers/products_listing_service.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/listing_controls_bar.dart';

/// نافذة سفلية مدمجة لاختيار ترتيب المنتجات مع تمييز الخيار المحدد بوضوح.
class ListingSortSheet extends StatelessWidget {
  final ListingSort current;

  const ListingSortSheet({super.key, required this.current});

  static Future<ListingSort?> show(
    BuildContext context, {
    required ListingSort current,
  }) {
    return showModalBottomSheet<ListingSort>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => ListingSortSheet(current: current),
    );
  }

  @override
  Widget build(BuildContext context) {
    const options = <ListingSort>[
      ListingSort.relevance,
      ListingSort.newest,
      ListingSort.popular,
      ListingSort.rating,
      ListingSort.priceLow,
      ListingSort.priceHigh,
      ListingSort.discountHigh,
    ];

    return Container(
      decoration: BoxDecoration(
        color: context.card,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(top: BorderSide(color: context.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 16, 16),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: context.border,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'ترتيب المنتجات',
                style: TextStyle(
                  color: context.foreground,
                  fontWeight: FontWeight.w900,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 10),
              for (final option in options)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Material(
                    color: option == current
                        ? context.primary.withValues(
                            alpha: context.isDark ? 0.16 : 0.08,
                          )
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => Navigator.of(context).pop(option),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                ListingControlsBar.sortLabel(option),
                                style: TextStyle(
                                  color: option == current
                                      ? context.primary
                                      : context.foreground,
                                  fontWeight: option == current
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                            Icon(
                              option == current
                                  ? Icons.check_circle_rounded
                                  : Icons.radio_button_unchecked_rounded,
                              size: 20,
                              color: option == current
                                  ? context.primary
                                  : context.mutedForeground,
                            ),
                          ],
                        ),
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

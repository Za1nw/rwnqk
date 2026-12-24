import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';

class FlashSaleHeader extends StatelessWidget {
  final int? hh;
  final int? mm;
  final int? ss;
  final VoidCallback? onSeeAll;

  const FlashSaleHeader({super.key, this.hh, this.mm, this.ss, this.onSeeAll});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // Flame Icon
        Container(
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            color: context.primary.withValues(alpha: 0.12),
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.local_fire_department_rounded,
            color: context.primary,
            size: 18,
          ),
        ),
        const SizedBox(width: 6),

        // Title
        Text(
          Tk.homeFlashSale.tr,
          style: TextStyle(
            color: context.foreground,
            fontWeight: FontWeight.w800,
            fontSize: 16,
          ),
        ),

        const Spacer(),

        // See All action
        if (onSeeAll != null)
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: onSeeAll,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    Tk.homeSeeAll.tr,
                    style: TextStyle(
                      color: context.primary,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(width: 2),
                  Icon(
                    Directionality.of(context) == TextDirection.rtl
                        ? Icons.chevron_left_rounded
                        : Icons.chevron_right_rounded,
                    color: context.primary,
                    size: 18,
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

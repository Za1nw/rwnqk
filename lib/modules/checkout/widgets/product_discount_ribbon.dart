import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';

class ProductDiscountRibbon extends StatelessWidget {
  final String text;

  const ProductDiscountRibbon({super.key, required this.text});

  @override
  Widget build(BuildContext context) {
    final bg = context.isDark ? BrandColors.burgundy : context.primary;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7.5, vertical: 3.5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          fontFamily: 'Cairo',
          height: 1.05,
          fontFeatures: [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

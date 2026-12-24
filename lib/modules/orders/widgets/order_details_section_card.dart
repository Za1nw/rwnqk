import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';

class OrderDetailsSectionCard extends StatelessWidget {
  final Widget child;

  const OrderDetailsSectionCard({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;

    return Container(
      decoration: BoxDecoration(
        color: context.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.border, width: 1.1),
        boxShadow: isDark
            ? const []
            : [
                BoxShadow(
                  color: context.shadow.withValues(alpha: 0.04),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
      ),
      padding: const EdgeInsets.all(16),
      child: child,
    );
  }
}

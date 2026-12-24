import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';

/// مؤشر خطوات الشراء الأربع، مصمم ليلائم عرض الهاتف مع اتجاه RTL.
class CartCheckoutStepper extends StatelessWidget {
  final int currentStep;

  const CartCheckoutStepper({super.key, required this.currentStep});

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    const titles = ['السلة', 'التوصيل', 'الدفع', 'التأكيد'];
    const icons = [
      Icons.shopping_bag_outlined,
      Icons.local_shipping_outlined,
      Icons.payment_rounded,
      Icons.check_circle_outline_rounded,
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final isWide = w >= 680;
        final hMargin = w > 1120 ? (w - 1120) / 2 + 16.0 : 16.0;

        return Container(
          margin: EdgeInsetsDirectional.fromSTEB(
            hMargin,
            isWide ? 6 : 8,
            hMargin,
            isWide ? 6 : 8,
          ),
          padding: EdgeInsets.symmetric(
            horizontal: isWide ? 14 : 10,
            vertical: isWide ? 7 : 10,
          ),
          decoration: BoxDecoration(
            color: context.card,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: context.border),
          ),
          child: Row(
            children: [
              for (var i = 0; i < titles.length; i++) ...[
                Expanded(
                  child: _StepItem(
                    title: titles[i],
                    icon: icons[i],
                    number: i + 1,
                    active: currentStep == i + 1,
                    completed: currentStep > i + 1,
                    dark: isDark,
                    inline: isWide,
                  ),
                ),
                if (i < titles.length - 1)
                  Container(
                    width: isWide ? 24 : 16,
                    height: 1.5,
                    margin: EdgeInsets.only(bottom: isWide ? 0 : 17),
                    decoration: BoxDecoration(
                      color: currentStep > i + 1
                          ? context.success
                          : context.border,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _StepItem extends StatelessWidget {
  const _StepItem({
    required this.title,
    required this.icon,
    required this.number,
    required this.active,
    required this.completed,
    required this.dark,
    this.inline = false,
  });
  final String title;
  final IconData icon;
  final int number;
  final bool active;
  final bool completed;
  final bool dark;
  final bool inline;

  @override
  Widget build(BuildContext context) {
    final accent = context.primary;
    final successColor = context.success;
    final textColor = active
        ? accent
        : (completed ? successColor : context.mutedForeground);

    final badge = Container(
      width: inline ? 26 : 30,
      height: inline ? 26 : 30,
      decoration: BoxDecoration(
        color: active
            ? accent
            : (completed ? successColor : context.muted),
        shape: BoxShape.circle,
      ),
      child: Icon(
        completed ? Icons.check_rounded : icon,
        size: inline ? 13 : 15,
        color: active
            ? context.primaryForeground
            : (completed
                  ? (dark ? AppColors.deepNight : Colors.white)
                  : textColor),
      ),
    );

    final label = Text(
      title,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: textColor,
        fontSize: inline ? 12 : 10,
        fontWeight: active ? FontWeight.w800 : FontWeight.w700,
        fontFamily: 'Cairo',
        height: 1.1,
      ),
    );

    if (inline) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          badge,
          const SizedBox(width: 6),
          Flexible(child: label),
        ],
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [badge, const SizedBox(height: 4), label],
    );
  }
}

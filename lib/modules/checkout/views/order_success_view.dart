import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/di/core_providers.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/routing/app_nav.dart';
import 'package:rwnaqk_frontend/core/utils/app_money_utils.dart';
import 'package:rwnaqk_frontend/core/utils/app_order_utils.dart';
import 'package:rwnaqk_frontend/core/widgets/feedback/app_toast.dart';
import 'package:rwnaqk_frontend/modules/home/providers/home_providers.dart';
import 'package:rwnaqk_frontend/modules/orders/data/models/order_model.dart';
import 'package:rwnaqk_frontend/routes/app_routes.dart';

/// شاشة نجاح الطلب الفاخرة (Order Success Screen)
///
/// تجربة استلام احتفالية راقية تعرض رقم الطلب وملخص الفاتورة
/// وتوفر وصولاً سهلاً لتتبع مسار الطلب أو العودة لمتابعة التسوق.
class OrderSuccessScreen extends StatefulWidget {
  const OrderSuccessScreen({super.key});

  @override
  State<OrderSuccessScreen> createState() => _OrderSuccessScreenState();
}

class _OrderSuccessScreenState extends State<OrderSuccessScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animController;
  late final Animation<double> _scaleAnimation;
  late final Animation<double> _fadeAnimation;

  OrderModel? _order;

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final args = ModalRoute.of(context)?.settings.arguments;
      if (args is OrderModel) {
        setState(() => _order = args);
      }
    });

    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );

    _scaleAnimation = CurvedAnimation(
      parent: _animController,
      curve: Curves.elasticOut,
    );

    _fadeAnimation = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeIn,
    );

    _animController.forward();
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  void _copyOrderId(String orderId) {
    Clipboard.setData(ClipboardData(text: orderId));
    AppToast.copied(
      message: 'تم نسخ رقم الطلب $orderId إلى الحافظة بنجاح',
      title: 'تم النسخ',
    );
  }

  void _goToHome() {
    try {
      globalProviderContainer
          .read(mainNavigationProvider.notifier)
          .changeTab(0);
    } catch (_) {}
    AppNav.offAllNamed(AppRoutes.main);
  }

  void _goToTracking() {
    if (_order != null) {
      AppNav.toNamed(AppRoutes.orderTracking, arguments: _order);
    } else {
      AppNav.offAllNamed(AppRoutes.orders);
    }
  }

  String _formatPaymentMethod(OrderModel? order) {
    final raw = (order?.details?.paymentMethodKey ?? order?.paymentMethod ?? '')
        .trim();
    if (raw.isEmpty) return 'الدفع عند الاستلام';
    switch (raw.toLowerCase()) {
      case 'cash_on_delivery':
      case 'cod':
        return 'الدفع عند الاستلام';
      case 'wallet':
      case 'electronic_wallet':
        return 'محفظة إلكترونية';
      case 'bank_transfer':
        return 'تحويل بنكي';
      default:
        return raw.tr;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final order = _order;
    final orderId = order?.id ?? '#ORD-994201';
    final total = order?.total ?? 0.0;
    final paymentMethod = _formatPaymentMethod(order);
    final address = order?.addressLine ?? 'صنعاء، اليمن';
    final shippingMethod =
        (order?.details?.shippingMethodKey ?? '').trim().isNotEmpty
        ? order!.details!.shippingMethodKey.tr
        : 'التوصيل القياسي';

    final isPendingCoordination = order?.status == 'pending_coordination';
    final statusBadgeText = AppOrderUtils.statusLabel(
      order?.status ?? 'order_placed',
    ).tr;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _goToHome();
        }
      },
      child: Scaffold(
        backgroundColor: context.background,
        bottomNavigationBar: SafeArea(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            decoration: BoxDecoration(
              color: isDark ? DarkColors.card : LightColors.background,
              border: Border(
                top: BorderSide(
                  color: context.border.withValues(alpha: isDark ? 0.9 : 0.75),
                  width: 1.0,
                ),
              ),
            ),
            child: Center(
              heightFactor: 1.0,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final isWideBar = constraints.maxWidth >= 560;

                    final trackButton = SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        onPressed: _goToTracking,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: context.primary,
                          foregroundColor: context.primaryForeground,
                          elevation: isDark ? 0 : 4,
                          shadowColor: isDark
                              ? Colors.transparent
                              : context.primary.withValues(alpha: 0.35),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.local_shipping_outlined, size: 20),
                            SizedBox(width: 8),
                            Text(
                              'تتبع مسار الشحنة',
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                fontFamily: 'Cairo',
                              ),
                            ),
                          ],
                        ),
                      ),
                    );

                    final homeButton = SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: OutlinedButton(
                        onPressed: _goToHome,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: context.foreground,
                          side: BorderSide(
                            color: context.border.withValues(
                              alpha: isDark ? 0.9 : 0.65,
                            ),
                            width: 1.2,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.storefront_outlined,
                              size: 19,
                              color: context.primary,
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                'متابعة التسوق والعودة للرئيسية',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: context.foreground,
                                  fontFamily: 'Cairo',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );

                    if (isWideBar) {
                      return Row(
                        key: const ValueKey('order_success_wide_actions'),
                        children: [
                          Expanded(flex: 6, child: trackButton),
                          const SizedBox(width: 12),
                          Expanded(flex: 5, child: homeButton),
                        ],
                      );
                    }

                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        trackButton,
                        const SizedBox(height: 10),
                        homeButton,
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final w = constraints.maxWidth;
              final hPadding = w >= 900 ? 28.0 : (w >= 520 ? 22.0 : 18.0);
              final isWide = w >= 760;

              Widget buildHeroCard() {
                return Container(
                  width: double.infinity,
                  padding: EdgeInsets.symmetric(
                    horizontal: isWide ? 28 : 20,
                    vertical: isWide ? 26 : 22,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    gradient: LinearGradient(
                      begin: AlignmentDirectional.topStart,
                      end: AlignmentDirectional.bottomEnd,
                      colors: isDark
                          ? const [DarkColors.popover, DarkColors.card]
                          : const [LightColors.background, LightColors.card],
                    ),
                    border: Border.all(
                      color: isDark
                          ? DarkColors.border
                          : BrandColors.burgundy.withValues(alpha: 0.12),
                      width: 1.2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: context.shadow.withValues(
                          alpha: isDark ? 0.28 : 0.08,
                        ),
                        blurRadius: 20,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      ScaleTransition(
                        scale: _scaleAnimation,
                        child: Container(
                          width: 104,
                          height: 104,
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: context.success.withValues(
                              alpha: isDark ? 0.16 : 0.12,
                            ),
                          ),
                          child: Container(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: context.success,
                              boxShadow: isDark
                                  ? null
                                  : [
                                      BoxShadow(
                                        color: context.success.withValues(
                                          alpha: 0.30,
                                        ),
                                        blurRadius: 18,
                                        offset: const Offset(0, 6),
                                      ),
                                    ],
                            ),
                            child: Center(
                              child: Icon(
                                Icons.check_rounded,
                                color: isDark
                                    ? DarkColors.background
                                    : Colors.white,
                                size: 48,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      FadeTransition(
                        opacity: _fadeAnimation,
                        child: Column(
                          children: [
                            Text(
                              'تم استلام طلبك بنجاح',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: context.foreground,
                                fontWeight: FontWeight.w900,
                                fontSize: isWide ? 24 : 21,
                                fontFamily: 'Cairo',
                              ),
                            ),
                            const SizedBox(height: 6),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 540),
                              child: Text(
                                isPendingCoordination
                                    ? 'تم تسجيل طلبك بنظام التنسيق الخاص؛ سيتم مراجعة عنوانك وإشعارك بتفاصيل التوصيل عبر صفحة تتبع الطلب.'
                                    : 'شكراً لتسوقك من رَوْنَقُك، تم تسجيل طلبك بنجاح وسنوافيك بتحديثات حالته أولاً بأول عبر صفحة تتبع الطلب.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: context.mutedForeground,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  fontFamily: 'Cairo',
                                  height: 1.45,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      Container(
                        padding: const EdgeInsetsDirectional.fromSTEB(
                          16,
                          4,
                          6,
                          4,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? DarkColors.muted
                              : LightColors.muted.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(99),
                          border: Border.all(
                            color: isDark
                                ? context.primary.withValues(alpha: 0.35)
                                : BrandColors.gold.withValues(alpha: 0.45),
                            width: 1.1,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'رقم الطلب:',
                              style: TextStyle(
                                color: context.mutedForeground,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                fontFamily: 'Cairo',
                              ),
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                orderId,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: context.primary,
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 0.5,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            InkWell(
                              onTap: () => _copyOrderId(orderId),
                              borderRadius: BorderRadius.circular(99),
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  minWidth: 40,
                                  minHeight: 40,
                                ),
                                child: Center(
                                  child: Icon(
                                    Icons.copy_rounded,
                                    size: 16,
                                    color: context.primary,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }

              Widget buildReceiptCard() {
                return Container(
                  decoration: BoxDecoration(
                    color: context.card,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: context.border.withValues(
                        alpha: isDark ? 1.0 : 0.65,
                      ),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: context.shadow.withValues(
                          alpha: isDark ? 0.22 : 0.06,
                        ),
                        blurRadius: 14,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        height: 4,
                        decoration: BoxDecoration(
                          gradient: isDark
                              ? BrandGradients.luxuryGold
                              : BrandGradients.royalBurgundy,
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.receipt_rounded,
                                  size: 18,
                                  color: context.primary,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'تفاصيل الفاتورة السريعة',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: context.foreground,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 14.5,
                                      fontFamily: 'Cairo',
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color:
                                        (isPendingCoordination
                                                ? context.warning
                                                : context.success)
                                            .withValues(
                                              alpha: isDark ? 0.16 : 0.12,
                                            ),
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                  child: Text(
                                    statusBadgeText,
                                    style: TextStyle(
                                      color: isPendingCoordination
                                          ? context.warning
                                          : context.success,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 10.5,
                                      fontFamily: 'Cairo',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Divider(
                              height: 1,
                              color: context.border.withValues(
                                alpha: isDark ? 0.7 : 0.45,
                              ),
                            ),
                            const SizedBox(height: 14),
                            _ReceiptRow(
                              label: 'المبلغ الإجمالي:',
                              value: AppMoneyUtils.riyal(total),
                              isEmphasized: true,
                              isDark: isDark,
                            ),
                            const SizedBox(height: 10),
                            _ReceiptRow(
                              label: 'طريقة الدفع:',
                              value: paymentMethod,
                              isDark: isDark,
                            ),
                            const SizedBox(height: 10),
                            _ReceiptRow(
                              label: 'وجهة التوصيل:',
                              value: address,
                              isDark: isDark,
                            ),
                            const SizedBox(height: 10),
                            _ReceiptRow(
                              label: 'طريقة التوصيل:',
                              value: isPendingCoordination
                                  ? 'تنسيق توصيل خاص'
                                  : shippingMethod,
                              isDark: isDark,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }

              return SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: EdgeInsets.symmetric(
                  horizontal: hPadding,
                  vertical: 20,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        buildHeroCard(),
                        const SizedBox(height: 18),
                        buildReceiptCard(),
                        const SizedBox(height: 28),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _ReceiptRow extends StatelessWidget {
  final String label;
  final String value;
  final bool isEmphasized;
  final bool isDark;

  const _ReceiptRow({
    required this.label,
    required this.value,
    this.isEmphasized = false,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            color: context.mutedForeground,
            fontSize: 12,
            fontWeight: FontWeight.w600,
            fontFamily: 'Cairo',
          ),
        ),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              color: isEmphasized ? context.primary : context.foreground,
              fontSize: isEmphasized ? 15 : 12.5,
              fontWeight: isEmphasized ? FontWeight.w800 : FontWeight.w700,
              fontFamily: 'Cairo',
            ),
          ),
        ),
      ],
    );
  }
}

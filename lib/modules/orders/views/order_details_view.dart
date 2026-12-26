import 'package:rwnaqk_frontend/modules/orders/widgets/order_receipt_action_card.dart';
import 'package:rwnaqk_frontend/modules/orders/widgets/order_receipt_upload_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/di/core_providers.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/routing/app_nav.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/utils/app_breakpoints.dart';
import 'package:rwnaqk_frontend/core/utils/app_date_utils.dart';
import 'package:rwnaqk_frontend/core/utils/app_money_utils.dart';
import 'package:rwnaqk_frontend/core/utils/app_order_utils.dart';
import 'package:rwnaqk_frontend/core/widgets/app_button.dart';
import 'package:rwnaqk_frontend/core/widgets/common/app_back_header.dart';
import 'package:rwnaqk_frontend/core/widgets/common/app_error_state.dart';
import 'package:rwnaqk_frontend/core/utils/app_notifier.dart';
import 'package:rwnaqk_frontend/core/widgets/dialogs/review_dialog.dart';
import 'package:rwnaqk_frontend/modules/orders/data/models/order_details_model.dart';
import 'package:rwnaqk_frontend/modules/orders/data/models/order_model.dart';
import 'package:rwnaqk_frontend/modules/orders/providers/orders_providers.dart';
import 'package:rwnaqk_frontend/modules/orders/widgets/order_details_info_card.dart';
import 'package:rwnaqk_frontend/modules/orders/widgets/order_details_items_card.dart';
import 'package:rwnaqk_frontend/modules/orders/widgets/order_details_skeleton.dart';
import 'package:rwnaqk_frontend/modules/orders/widgets/order_details_summary_card.dart';
import 'package:rwnaqk_frontend/modules/orders/widgets/order_tracking_summary_card.dart';
import 'package:rwnaqk_frontend/routes/app_routes.dart';

class OrderDetailsScreen extends ConsumerStatefulWidget {
  const OrderDetailsScreen({super.key});

  @override
  ConsumerState<OrderDetailsScreen> createState() => _OrderDetailsScreenState();
}

class _OrderDetailsScreenState extends ConsumerState<OrderDetailsScreen> {
  bool _requestedDetails = false;
  bool _isLoadingDetails = false;
  String? _loadError;
  bool _isBusyAction = false;

  OrderModel? _getOrderFromArgs(BuildContext context) {
    final args = ModalRoute.of(context)?.settings.arguments;
    final orders = ref.watch(ordersProvider).orders;

    if (args is OrderModel) {
      final found = orders.where((item) => item.id == args.id).firstOrNull;
      return found ?? args;
    }
    if (args is String) {
      return orders.where((item) => item.id == args).firstOrNull;
    }
    return null;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_requestedDetails) return;
    final args = ModalRoute.of(context)?.settings.arguments;
    final target = args is OrderModel
        ? args
        : (args is String
              ? ref
                    .read(ordersProvider)
                    .orders
                    .where((o) => o.id == args)
                    .firstOrNull
              : null);
    if (target != null) {
      _requestedDetails = true;
      if (target.details == null) {
        _isLoadingDetails = true;
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _fetchOrderDetails(target);
        }
      });
    }
  }

  Future<void> _fetchOrderDetails(OrderModel target) async {
    if (!mounted) return;
    setState(() {
      _isLoadingDetails = true;
      _loadError = null;
    });
    final details = await ref
        .read(ordersProvider.notifier)
        .loadOrderDetails(target);
    if (!mounted) return;
    setState(() {
      _isLoadingDetails = false;
      if (details == null && target.details == null) {
        _loadError =
            ref.read(ordersProvider).errorMessage ??
            'تعذر تحميل تفاصيل الطلب، يرجى المحاولة مرة أخرى.';
      }
    });
  }

  Future<void> _handleAcceptCustomDelivery(OrderModel order) async {
    if (_isBusyAction) return;
    setState(() => _isBusyAction = true);
    final ok = await ref
        .read(ordersProvider.notifier)
        .acceptCustomDelivery(order);
    if (!mounted) return;
    setState(() => _isBusyAction = false);
    if (ok) {
      AppToast.success(
        Tk.ordersCustomDeliveryAcceptSuccess.tr,
        title: Tk.commonDone.tr,
      );
    } else {
      AppToast.error(
        ref.read(ordersProvider).errorMessage ??
            Tk.ordersCustomDeliveryAcceptError.tr,
        title: Tk.commonError.tr,
      );
    }
  }

  Future<void> _handleCancelOrder(OrderModel order) async {
    if (_isBusyAction) return;
    setState(() => _isBusyAction = true);
    final ok = await ref
        .read(ordersProvider.notifier)
        .cancelOrder(order.apiOrderId);
    if (!mounted) return;
    setState(() => _isBusyAction = false);
    if (ok) {
      AppToast.success(Tk.ordersCancelSuccess.tr, title: Tk.commonDone.tr);
    } else {
      AppToast.error(
        ref.read(ordersProvider).errorMessage ?? Tk.ordersCancelError.tr,
        title: Tk.commonError.tr,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final order = _getOrderFromArgs(context);

    if (order == null) {
      return Scaffold(
        backgroundColor: context.background,
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.receipt_long_outlined,
                    size: 56,
                    color: context.muted,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    Tk.ordersTrackingMissingTitle.tr,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: context.foreground,
                      fontWeight: FontWeight.w900,
                      fontSize: 17,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    Tk.ordersTrackingMissingMessage.tr,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: context.muted,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final details = order.details;
    final canTrackOrder = !const {
      'delivered',
      'cancelled',
      'canceled',
      'returned',
    }.contains(order.status.trim().toLowerCase());

    return Scaffold(
      backgroundColor: context.background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final w = constraints.maxWidth;
            final hPadding = w >= AppBreakpoints.large
                ? 28.0
                : (w >= AppBreakpoints.compact ? 22.0 : 18.0);
            final isWide = w >= 820;

            Widget buildItemsCard() {
              return OrderDetailsItemsCard(
                items: details!.items,
                onReviewItem: order.status.trim().toLowerCase() == 'delivered'
                    ? (item) {
                        final productId = item.productId;
                        if (productId == null || productId.isEmpty) {
                          AppNotifier.error('تعذر تحديد معرف المنتج للتقييم');
                          return;
                        }
                        ReviewDialog.show(
                          context,
                          title: Tk.reviewsDialogTitle.tr,
                          subtitle: item.title,
                          orderId: order.id,
                          onSubmit: (rating, comment) async {
                            try {
                              await ref
                                  .read(productsRepositoryProvider)
                                  .addProductReview(
                                    productId: productId,
                                    rating: rating.toDouble(),
                                    comment: comment,
                                  );
                              AppNotifier.success('تم إرسال تقييمك بنجاح');
                            } catch (_) {
                              AppNotifier.error(
                                'تعذر إرسال التقييم، حاول لاحقاً',
                              );
                            }
                          },
                        );
                      }
                    : null,
              );
            }

            Widget buildSummaryCard() {
              return OrderTrackingSummaryCard(
                id: order.id,
                status: order.status,
                createdAt: order.createdAt,
                itemsCount: order.itemsCount,
                total: order.total,
                addressLine: order.addressLine,
                deliveryName: order.deliveryName,
                deliveryPhone: order.deliveryPhone,
              );
            }

            Widget buildDeliveryInfoCard() {
              return OrderDetailsInfoCard(
                title: Tk.ordersDetailsDeliveryInfo.tr,
                icon: Icons.local_shipping_outlined,
                rows: [
                  OrderDetailsInfoRow(
                    icon: Icons.person_outline_rounded,
                    label: Tk.addressesContactInformation.tr,
                    value: '${details!.deliveryName}\n${details.deliveryPhone}',
                  ),
                  OrderDetailsInfoRow(
                    icon: Icons.location_on_outlined,
                    label: Tk.addressesShippingAddress.tr,
                    value: details.addressLine,
                  ),
                  OrderDetailsInfoRow(
                    icon: Icons.local_shipping_outlined,
                    label: Tk.cartPaymentShipping.tr,
                    value: details.shippingMethodKey.tr,
                  ),
                  OrderDetailsInfoRow(
                    icon: Icons.calendar_month_outlined,
                    label: Tk.ordersDetailsDate.tr,
                    value: AppDateUtils.formatYmd(order.createdAt),
                  ),
                ],
              );
            }

            Widget buildPaymentInfoCard() {
              return OrderDetailsInfoCard(
                title: Tk.ordersDetailsPaymentInfo.tr,
                icon: Icons.payments_outlined,
                rows: [
                  OrderDetailsInfoRow(
                    icon: Icons.payments_outlined,
                    label: Tk.cartPaymentMethod.tr,
                    value: details!.paymentMethodKey.tr,
                  ),
                  if ((details.paymentStatus ?? '').trim().isNotEmpty)
                    OrderDetailsInfoRow(
                      icon: Icons.verified_outlined,
                      label: Tk.ordersPaymentStatusLabel.tr,
                      value: AppOrderUtils.paymentStatusLabel(
                        details.paymentStatus!,
                      ).tr,
                    ),
                  OrderDetailsInfoRow(
                    icon: Icons.receipt_long_outlined,
                    label: Tk.ordersDetailsOrderId.tr,
                    value: order.id,
                  ),
                ],
              );
            }

            Widget buildPriceSummaryCard() {
              return OrderDetailsSummaryCard(
                subtotal: details!.subtotal,
                discountAmount: details.discountAmount,
                productDiscountAmount: details.productDiscountAmount,
                shippingFee: details.shippingFee,
                total: details.total,
              );
            }

            List<Widget> buildActionButtons() {
              if (order.status.trim().toLowerCase() == 'delivered') {
                return const [];
              }
              return [
                if (AppOrderUtils.canCancel(order.status) &&
                    !details!.isFeeProposed &&
                    !details.isHandedToExternalCarrier) ...[
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _isBusyAction
                          ? null
                          : () => _handleCancelOrder(order),
                      icon: const Icon(
                        Icons.close_rounded,
                        color: Color(0xFFDC2626),
                      ),
                      label: Text(
                        Tk.ordersActionCancel.tr,
                        style: const TextStyle(
                          color: Color(0xFFDC2626),
                          fontWeight: FontWeight.w800,
                          fontFamily: 'Cairo',
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        side: const BorderSide(color: Color(0xFFDC2626)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                ],
                if (canTrackOrder) ...[
                  const SizedBox(height: 16),
                  AppButton(
                    text: Tk.ordersDetailsTrackOrder.tr,
                    icon: Icons.local_shipping_outlined,
                    onPressed: () => AppNav.toNamed(
                      AppRoutes.orderTracking,
                      arguments: order,
                    ),
                  ),
                ],
              ];
            }

            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1120),
                child: ListView(
                  padding: EdgeInsetsDirectional.fromSTEB(
                    hPadding,
                    12,
                    hPadding,
                    24,
                  ),
                  children: [
                    AppBackHeader(
                      title: Tk.ordersDetailsTitle.tr,
                      onBack: AppNav.back,
                      trailingIcon: Icons.local_shipping_outlined,
                      onTrailingTap: canTrackOrder && details != null
                          ? () => AppNav.toNamed(
                              AppRoutes.orderTracking,
                              arguments: order,
                            )
                          : null,
                    ),
                    const SizedBox(height: 12),
                    if (details == null &&
                        (_isLoadingDetails || _loadError == null))
                      const OrderDetailsSkeleton()
                    else if (details == null)
                      Padding(
                        padding: const EdgeInsets.only(top: 24),
                        child: AppErrorState(
                          title: 'تعذر تحميل تفاصيل الطلب',
                          subtitle: _loadError,
                          buttonText: 'إعادة المحاولة',
                          expanded: false,
                          onRetry: () => _fetchOrderDetails(order),
                        ),
                      )
                    else ...[
                      if (_isLoadingDetails)
                        const Padding(
                          padding: EdgeInsets.only(bottom: 12),
                          child: LinearProgressIndicator(minHeight: 2.5),
                        ),
                      if (details.hasExternalCarrierInfo) ...[
                        _ExternalCarrierCard(details: details),
                        const SizedBox(height: 12),
                      ],
                      if (details.isFeeProposed) ...[
                        _CustomDeliveryFeeCard(
                          details: details,
                          isBusy: _isBusyAction,
                          onAccept: () => _handleAcceptCustomDelivery(order),
                          onCancel: () => _handleCancelOrder(order),
                        ),
                        const SizedBox(height: 12),
                      ],
                      if (details.isReceiptRejected ||
                          details.isAwaitingReceiptUpload) ...[
                        OrderReceiptActionCard(
                          details: details,
                          isBusy: _isBusyAction,
                          onReupload: () =>
                              OrderReceiptUploadSheet.show(context, order),
                        ),
                        const SizedBox(height: 12),
                      ],
                      if (isWide)
                        Row(
                          key: const ValueKey('order_details_wide_layout'),
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 6,
                              child: Column(
                                children: [
                                  buildSummaryCard(),
                                  const SizedBox(height: 14),
                                  buildItemsCard(),
                                ],
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              flex: 5,
                              child: Column(
                                children: [
                                  buildDeliveryInfoCard(),
                                  const SizedBox(height: 14),
                                  buildPaymentInfoCard(),
                                  const SizedBox(height: 14),
                                  buildPriceSummaryCard(),
                                  ...buildActionButtons(),
                                ],
                              ),
                            ),
                          ],
                        )
                      else ...[
                        buildSummaryCard(),
                        const SizedBox(height: 12),
                        buildItemsCard(),
                        const SizedBox(height: 12),
                        buildDeliveryInfoCard(),
                        const SizedBox(height: 12),
                        buildPaymentInfoCard(),
                        const SizedBox(height: 12),
                        buildPriceSummaryCard(),
                        ...buildActionButtons(),
                      ],
                    ],
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ExternalCarrierCard extends StatelessWidget {
  const _ExternalCarrierCard({required this.details});

  final OrderDetailsModel details;

  Future<void> _callCarrier(String phone) async {
    final cleaned = phone.replaceAll(RegExp(r'\s+'), '');
    if (cleaned.isEmpty) return;
    final uri = Uri(scheme: 'tel', path: cleaned);
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final carrierName = details.externalCarrierName?.trim() ?? '';
    final carrierPhone = details.externalCarrierPhone?.trim() ?? '';
    final tracking = details.externalCarrierTracking?.trim() ?? '';
    final notes = details.coordinationNotes?.trim() ?? '';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF0EA5E9).withValues(
          alpha: context.isDark ? 0.14 : 0.08,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF0EA5E9).withValues(alpha: 0.4),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.local_shipping_outlined, color: Color(0xFF0284C7)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  Tk.ordersCarrierCardTitle.tr,
                  style: TextStyle(
                    color: context.foreground,
                    fontWeight: FontWeight.w900,
                    fontSize: 13.5,
                    fontFamily: 'Cairo',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (carrierName.isNotEmpty)
            Text(
              '${Tk.ordersCarrierNameLabel.tr}: $carrierName',
              style: TextStyle(
                color: context.foreground,
                fontWeight: FontWeight.w700,
                fontSize: 13,
                fontFamily: 'Cairo',
              ),
            ),
          if (tracking.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              '${Tk.ordersCarrierTrackingLabel.tr}: $tracking',
              style: TextStyle(
                color: context.mutedForeground,
                fontWeight: FontWeight.w600,
                fontSize: 12.5,
                fontFamily: 'Cairo',
              ),
            ),
          ],
          if (notes.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              '${Tk.ordersCarrierNotesLabel.tr}: $notes',
              style: TextStyle(
                color: context.mutedForeground,
                fontWeight: FontWeight.w600,
                fontSize: 12,
                fontFamily: 'Cairo',
              ),
            ),
          ],
          if (carrierPhone.isNotEmpty) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => _callCarrier(carrierPhone),
                icon: const Icon(Icons.phone_in_talk_rounded, size: 18),
                label: Text(
                  '${Tk.ordersCarrierCallButton.tr} ($carrierPhone)',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontFamily: 'Cairo',
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0284C7),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CustomDeliveryFeeCard extends StatelessWidget {
  const _CustomDeliveryFeeCard({
    required this.details,
    required this.isBusy,
    required this.onAccept,
    required this.onCancel,
  });

  final OrderDetailsModel details;
  final bool isBusy;
  final VoidCallback onAccept;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final fee = details.proposedCustomShippingFee ?? 0.0;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF59E0B).withValues(alpha: isDark ? 0.14 : 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFFF59E0B).withValues(alpha: 0.40),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.support_agent_rounded, color: Color(0xFFD97706)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  Tk.ordersCustomDeliveryProposedTitle.tr,
                  style: TextStyle(
                    color: context.foreground,
                    fontWeight: FontWeight.w900,
                    fontSize: 13.5,
                    fontFamily: 'Cairo',
                  ),
                ),
              ),
              Text(
                AppMoneyUtils.riyal(fee),
                style: const TextStyle(
                  color: Color(0xFFD97706),
                  fontWeight: FontWeight.w900,
                  fontSize: 14,
                  fontFamily: 'Cairo',
                ),
              ),
            ],
          ),
          if (details.priceAcceptanceExpiresAt != null) ...[
            const SizedBox(height: 6),
            Text(
              Tk.ordersCustomDeliveryDeadline.trParams({
                'date': AppDateUtils.formatYmdHm(
                  details.priceAcceptanceExpiresAt!,
                ),
              }),
              style: TextStyle(
                color: context.mutedForeground,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                fontFamily: 'Cairo',
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  onPressed: isBusy ? null : onAccept,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF10B981),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    Tk.ordersCustomDeliveryAccept.tr,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontFamily: 'Cairo',
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  onPressed: isBusy ? null : onCancel,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFDC2626),
                    side: const BorderSide(color: Color(0xFFDC2626)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    Tk.ordersActionCancel.tr,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontFamily: 'Cairo',
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

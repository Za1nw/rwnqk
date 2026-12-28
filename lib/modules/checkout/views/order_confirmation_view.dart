import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/routing/app_nav.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/utils/app_checkout_utils.dart';
import 'package:rwnaqk_frontend/core/utils/app_money_utils.dart';
import 'package:rwnaqk_frontend/core/widgets/feedback/app_toast.dart';
import 'package:rwnaqk_frontend/modules/cart/providers/cart_providers.dart';
import 'package:rwnaqk_frontend/modules/cart/widgets/cart_checkout_stepper.dart';
import 'package:rwnaqk_frontend/modules/cart/widgets/cart_total_bar.dart';
import 'package:rwnaqk_frontend/modules/cart/widgets/mini_item_price_tile.dart';
import 'package:rwnaqk_frontend/modules/checkout/data/models/wallet_transfer_account.dart';
import 'package:rwnaqk_frontend/modules/checkout/providers/checkout_providers.dart';
import 'package:rwnaqk_frontend/modules/checkout/providers/payment_methods_provider.dart';
import 'package:rwnaqk_frontend/modules/customer/data/models/shipping_address.dart';
import 'package:rwnaqk_frontend/modules/customer/providers/addresses_providers.dart';
import 'package:rwnaqk_frontend/routes/app_routes.dart';

/// شاشة مرحلة التأكيد النهائية للطلب (Step 3: Confirmation)
///
/// تتيح للمشتري مراجعة كافة بيانات الطلب والشحن والدفع قبل الخصم أو التأكيد النهائي
/// معتمدة كلياً على Riverpod 3 وخالية تماماً من GetX
class OrderConfirmationScreen extends ConsumerWidget {
  const OrderConfirmationScreen({super.key});

  Future<void> _handleConfirmOrder({
    required BuildContext context,
    required WidgetRef ref,
    required CartState cart,
    required CartQuoteState quote,
    required ShippingAddress address,
    required dynamic contact,
    required CheckoutState checkout,
    required WalletTransferAccount? walletAccount,
  }) async {
    final notifier = ref.read(checkoutFlowProvider.notifier);

    final order = await notifier.submitCheckout(
      cart: cart,
      quote: quote,
      address: address,
      contact: contact,
      walletAccount: walletAccount,
    );

    if (order != null) {
      AppNav.offAllNamed(AppRoutes.orderSuccess, arguments: order);
    } else {
      final err =
          ref.read(checkoutFlowProvider).errorMessage ??
          'فشل إتمام الطلب، يرجى المحاولة لاحقاً';
      AppToast.error(err, title: 'خطأ في إتمام الطلب');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cart = ref.watch(cartProvider);
    final quote = ref.watch(cartQuoteProvider);
    final checkout = ref.watch(checkoutFlowProvider);
    final paymentMethods = ref.watch(paymentMethodsProvider);
    final address =
        ref.watch(selectedAddressProvider) ??
        ref.watch(defaultAddressProvider) ??
        ShippingAddress.empty();
    final contact = ref.watch(customerContactInfoProvider);

    final accounts = paymentMethods.walletAccounts;
    final safeWalletIdx = accounts.isEmpty
        ? 0
        : checkout.selectedWalletAccountIndex.clamp(0, accounts.length - 1);
    final WalletTransferAccount? selectedWalletAccount =
        (checkout.isWalletPayment && accounts.isNotEmpty)
        ? accounts[safeWalletIdx]
        : null;

    final addrId = int.tryParse(address.id.trim());
    final itemsKey = CartQuoteNotifier.buildItemsKey(cart.items);
    final quoteMatches =
        addrId != null &&
        addrId > 0 &&
        quote.matchesContext(addressId: addrId, itemsKey: itemsKey);
    final isCustomCoord = quote.isCustomCoordination;
    final selectedDelivery = quote.selectedDeliveryType;
    final shippingTitle = isCustomCoord
        ? 'تنسيق توصيل خاص'
        : (selectedDelivery?.displayName ?? 'التوصيل المحدد');
    final durationText = isCustomCoord
        ? 'ستتواصل الإدارة معك لتحديد رسوم التوصيل إلى منطقتك'
        : ((selectedDelivery?.formattedDuration.isNotEmpty ?? false)
              ? selectedDelivery!.formattedDuration
              : 'تُحسب المدة وفق نوع التوصيل المحدد');

    final subtotal = quote.isValid ? quote.subtotal : cart.subtotal;
    final productDiscount = quote.isValid ? quote.productDiscountTotal : 0.0;
    final netSubtotal = quote.isValid ? quote.netSubtotal : cart.subtotal;
    final finalTotal = quote.isValid
        ? quote.grandTotal
        : (netSubtotal + quote.shippingFee - quote.discountAmount);
    final isSubmitting = checkout.isSubmitting;
    final canConfirm =
        !isSubmitting &&
        cart.isNotEmpty &&
        quoteMatches &&
        paymentMethods.isLoaded &&
        (!isCustomCoord || checkout.customCoordinationAccepted) &&
        (!checkout.isWalletPayment ||
            (selectedWalletAccount != null &&
                (isCustomCoord || checkout.hasUploadedReceipt)));

    return Scaffold(
      backgroundColor: context.background,
      bottomNavigationBar: CartTotalBar(
        total: finalTotal,
        enabled: canConfirm,
        totalLabel: isCustomCoord ? 'صافي المنتجات مؤقتاً' : Tk.cartTotal.tr,
        helperText: isCustomCoord
            ? 'طلب تنسيق خاص — لا يشمل رسوم التوصيل بعد'
            : 'المبلغ الإجمالي المستحق من الخادم شامل الشحن',
        checkoutText: isSubmitting
            ? 'جاري تأكيد الطلب...'
            : 'تأكيد الطلب نهائياً',
        checkoutIcon: Icons.check_circle_rounded,
        buttonWidth: 175,
        onCheckout: () {
          _handleConfirmOrder(
            context: context,
            ref: ref,
            cart: cart,
            quote: quote,
            address: address,
            contact: contact,
            checkout: checkout,
            walletAccount: selectedWalletAccount,
          );
        },
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Header Top Bar
            _buildTopBar(context),

            // Stepper: Step 3 (التأكيد)
            const CartCheckoutStepper(currentStep: 4),

            // Main Content
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final w = constraints.maxWidth;
                  final hPadding = w >= 900 ? 28.0 : (w >= 520 ? 22.0 : 16.0);
                  final isWide = w >= 840;

                  Widget buildReviewColumn() {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildSecurityBanner(context),
                        const SizedBox(height: 14),
                        _ReviewSummaryCard(
                          address: address.formatted,
                          contactPhone: address.resolveDeliveryPhone(
                            contact.phone,
                          ),
                          contactPhoneHint: address.hasDedicatedPhone
                              ? 'رقم العنوان'
                              : 'رقم التواصل',
                          shipping: shippingTitle,
                          duration: durationText,
                          shippingFee: isCustomCoord ? null : quote.shippingFee,
                          payment: checkout.isWalletPayment
                              ? 'محفظة إلكترونية'
                              : 'الدفع عند الاستلام',
                          receiptAttached: checkout.hasReceipt,
                          onEditShipping: () =>
                              AppNav.toNamed(AppRoutes.shipping),
                          onEditPayment: () =>
                              AppNav.toNamed(AppRoutes.payment),
                        ),
                        const SizedBox(height: 14),
                        _buildItemsReviewCard(context, cart),
                      ],
                    );
                  }

                  Widget buildInvoiceColumn() {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildOrderNotesCard(context, ref),
                        const SizedBox(height: 14),
                        _buildInvoiceSummaryCard(
                          context,
                          subtotal: subtotal,
                          productDiscount: productDiscount,
                          hasCoupon: quote.discountAmount > 0,
                          couponCode: quote.couponCode ?? '',
                          couponDiscount: quote.discountAmount,
                          shippingFee: quote.shippingFee,
                          finalTotal: finalTotal,
                          isCustomCoordination: isCustomCoord,
                        ),
                      ],
                    );
                  }

                  return SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: EdgeInsetsDirectional.fromSTEB(
                      hPadding,
                      6,
                      hPadding,
                      120,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1120),
                        child: isWide
                            ? Row(
                                key: const ValueKey('confirmation_wide_layout'),
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(flex: 6, child: buildReviewColumn()),
                                  const SizedBox(width: 18),
                                  Expanded(
                                    flex: 5,
                                    child: buildInvoiceColumn(),
                                  ),
                                ],
                              )
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  buildReviewColumn(),
                                  const SizedBox(height: 14),
                                  buildInvoiceColumn(),
                                  const SizedBox(height: 24),
                                ],
                              ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar(BuildContext context) {
    final isDark = context.isDark;

    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 16, 10),
      decoration: BoxDecoration(
        color: context.card,
        border: Border(
          bottom: BorderSide(
            color: context.border,
            width: 1.0,
          ),
        ),
      ),
      child: Row(
        children: [
          InkWell(
            onTap: () => Navigator.of(context).pop(),
            borderRadius: BorderRadius.circular(10),
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: context.muted,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                Icons.arrow_back_ios_new_rounded,
                size: 18,
                color: context.foreground,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'مراجعة وتأكيد الطلب',
                  style: TextStyle(
                    color: context.foreground,
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    fontFamily: 'Cairo',
                    height: 1.1,
                  ),
                ),
                Text(
                  'يرجى التأكد من صحة بياناتك قبل التأكيد النهائي',
                  style: TextStyle(
                    color: context.mutedForeground,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    fontFamily: 'Cairo',
                    height: 1.1,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(
              color: context.primary.withValues(alpha: isDark ? 0.15 : 0.10),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              'خطوة 3 من 3',
              style: TextStyle(
                color: context.primary,
                fontWeight: FontWeight.w800,
                fontSize: 11,
                fontFamily: 'Cairo',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSecurityBanner(BuildContext context) {
    final isDark = context.isDark;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: context.success.withValues(alpha: isDark ? 0.14 : 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: context.success.withValues(alpha: 0.35),
          width: 1.0,
        ),
      ),
      child: Row(
        children: [
          Icon(Icons.shield_outlined, size: 20, color: context.success),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'طلبك محمي ومضمون 100% وفق أعلى معايير الجودة والأمان الملكية',
              style: TextStyle(
                color: context.foreground,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                fontFamily: 'Cairo',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildItemsReviewCard(BuildContext context, CartState cart) {
    return Container(
      decoration: BoxDecoration(
        color: context.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.border.withValues(alpha: 0.35)),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'المنتجات المطلوبة',
                  style: TextStyle(
                    color: context.foreground,
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                    fontFamily: 'Cairo',
                  ),
                ),
                Text(
                  '${cart.totalQuantity} قطع',
                  style: TextStyle(
                    color: context.mutedForeground,
                    fontWeight: FontWeight.w700,
                    fontSize: 11.5,
                    fontFamily: 'Cairo',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Divider(height: 1, color: context.border.withValues(alpha: 0.25)),
          const SizedBox(height: 6),
          for (var i = 0; i < cart.items.length; i++) ...[
            MiniItemPriceTile(
              imageUrl: cart.items[i].imageUrl,
              badgeCount: cart.items[i].quantity,
              title: cart.items[i].title.tr,
              subtitle: AppCheckoutUtils.paymentItemSubtitle(
                cart.items[i].originalProduct,
                quantity: cart.items[i].quantity,
                variantText: cart.items[i].variantText,
              ),
              priceText: AppMoneyUtils.riyal(cart.items[i].lineTotal),
            ),
            if (i != cart.items.length - 1)
              Divider(
                height: 1,
                thickness: 1,
                color: context.border,
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildOrderNotesCard(BuildContext context, WidgetRef ref) {
    return Container(
      decoration: BoxDecoration(
        color: context.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.border.withValues(alpha: 0.35)),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.notes_rounded, size: 18, color: context.primary),
              const SizedBox(width: 8),
              Text(
                'ملاحظات إضافية للمندوب (اختياري)',
                style: TextStyle(
                  color: context.foreground,
                  fontWeight: FontWeight.w800,
                  fontSize: 12.5,
                  fontFamily: 'Cairo',
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            onChanged: (val) {
              ref.read(checkoutFlowProvider.notifier).setOrderNotes(val);
            },
            maxLines: 2,
            style: TextStyle(
              color: context.foreground,
              fontSize: 12.5,
              fontFamily: 'Cairo',
            ),
            decoration: InputDecoration(
              hintText: 'مثال: يرجى الاتصال قبل الوصول، العمارة رقم 5...',
              hintStyle: TextStyle(
                color: context.mutedForeground.withValues(alpha: 0.7),
                fontSize: 11.5,
                fontFamily: 'Cairo',
              ),
              filled: true,
              fillColor: context.background,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(
                  color: context.border.withValues(alpha: 0.3),
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(
                  color: context.border.withValues(alpha: 0.3),
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: context.primary, width: 1.2),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInvoiceSummaryCard(
    BuildContext context, {
    required double subtotal,
    double productDiscount = 0.0,
    required bool hasCoupon,
    required String couponCode,
    required double couponDiscount,
    required double shippingFee,
    required double finalTotal,
    bool isCustomCoordination = false,
  }) {
    final isDark = context.isDark;

    return Container(
      decoration: BoxDecoration(
        color: context.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.border, width: 1.1),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: context.primary.withValues(
                    alpha: isDark ? 0.14 : 0.08,
                  ),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  Icons.receipt_long_rounded,
                  size: 16,
                  color: context.primary,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'الفاتورة والملخص المالي النهائي',
                style: TextStyle(
                  color: context.foreground,
                  fontWeight: FontWeight.w900,
                  fontSize: 14,
                  fontFamily: 'Cairo',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: context.border.withValues(alpha: 0.3)),
          const SizedBox(height: 12),
          _InvoiceRow(
            label: 'المجموع الفرعي للمنتجات:',
            value: AppMoneyUtils.riyal(subtotal),
            isDark: isDark,
          ),
          if (productDiscount > 0) ...[
            const SizedBox(height: 8),
            _InvoiceRow(
              label: 'خصم المنتجات:',
              value: '- ${AppMoneyUtils.riyal(productDiscount)}',
              isDiscount: true,
              isDark: isDark,
            ),
          ],
          const SizedBox(height: 8),
          _InvoiceRow(
            label: 'رسوم الشحن والتوصيل:',
            value: isCustomCoordination
                ? 'ستتواصل الإدارة معك لتحديد الرسوم إلى منطقتك'
                : (shippingFee <= 0
                      ? 'مجاني'
                      : AppMoneyUtils.riyal(shippingFee)),
            isDark: isDark,
          ),
          if (hasCoupon) ...[
            const SizedBox(height: 8),
            _InvoiceRow(
              label: 'خصم الكوبون ($couponCode):',
              value: '- ${AppMoneyUtils.riyal(couponDiscount)}',
              isDiscount: true,
              isDark: isDark,
            ),
          ],
          const SizedBox(height: 14),
          Divider(height: 1, color: context.border.withValues(alpha: 0.45)),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: context.primary.withValues(alpha: isDark ? 0.12 : 0.06),
              borderRadius: BorderRadius.circular(12),
            ),
            child: _InvoiceRow(
              label: isCustomCoordination
                  ? 'صافي المنتجات مؤقتاً (دون التوصيل):'
                  : 'المبلغ الإجمالي النهائي:',
              value: AppMoneyUtils.riyal(finalTotal),
              isTotal: true,
              isDark: isDark,
            ),
          ),
        ],
      ),
    );
  }
}

class _ReviewSummaryCard extends StatelessWidget {
  const _ReviewSummaryCard({
    required this.address,
    required this.contactPhone,
    required this.contactPhoneHint,
    required this.shipping,
    required this.duration,
    required this.shippingFee,
    required this.payment,
    required this.receiptAttached,
    required this.onEditShipping,
    required this.onEditPayment,
  });
  final String address;
  final String contactPhone;
  final String contactPhoneHint;
  final String shipping;
  final String duration;
  final double? shippingFee;
  final String payment;
  final bool receiptAttached;
  final VoidCallback onEditShipping;
  final VoidCallback onEditPayment;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: context.card,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: context.border),
    ),
    child: Column(
      children: [
        _row(
          context,
          icon: Icons.local_shipping_outlined,
          title: shipping,
          subtitle: '$address${duration.isEmpty ? '' : ' • $duration'}',
          phoneNumber: contactPhone.trim(),
          phoneLabel: contactPhoneHint,
          trailing: shippingFee == null
              ? 'بعد التنسيق'
              : AppMoneyUtils.riyal(shippingFee!),
          actionLabel: 'تغيير',
          onEdit: onEditShipping,
        ),
        Divider(color: context.border.withValues(alpha: .35)),
        _row(
          context,
          icon: Icons.payment_rounded,
          title: payment,
          subtitle: receiptAttached ? 'تم إرفاق سند التحويل' : '',
          trailing: '',
          actionLabel: 'تعديل',
          onEdit: onEditPayment,
        ),
      ],
    ),
  );

  Widget _row(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    String phoneNumber = '',
    String phoneLabel = '',
    required String trailing,
    String actionLabel = 'تعديل',
    required VoidCallback onEdit,
  }) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Icon(
          icon,
          color: context.primary,
          size: 20,
        ),
      ),
      const SizedBox(width: 9),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: context.foreground,
                fontWeight: FontWeight.w800,
                fontFamily: 'Cairo',
              ),
            ),
            if (subtitle.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: context.mutedForeground,
                  fontSize: 11.5,
                  fontFamily: 'Cairo',
                ),
              ),
            ],
            if (phoneNumber.isNotEmpty) ...[
              const SizedBox(height: 6),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.phone_outlined,
                    size: 14,
                    color: context.primary,
                  ),
                  const SizedBox(width: 5),
                  if (phoneLabel.isNotEmpty) ...[
                    Text(
                      '$phoneLabel:',
                      style: TextStyle(
                        color: context.mutedForeground,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        fontFamily: 'Cairo',
                      ),
                    ),
                    const SizedBox(width: 5),
                  ],
                  Flexible(
                    child: Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        phoneNumber,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: context.foreground,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          fontFamily: 'Cairo',
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
      const SizedBox(width: 8),
      Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (trailing.isNotEmpty) ...[
            Text(
              trailing,
              style: TextStyle(
                color: context.foreground,
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                fontFamily: 'Cairo',
              ),
            ),
            const SizedBox(height: 4),
          ],
          TextButton(
            onPressed: onEdit,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              actionLabel,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 12,
                fontFamily: 'Cairo',
              ),
            ),
          ),
        ],
      ),
    ],
  );
}

class _InvoiceRow extends StatelessWidget {
  final String label;
  final String value;
  final bool isDiscount;
  final bool isTotal;
  final bool isDark;

  const _InvoiceRow({
    required this.label,
    required this.value,
    this.isDiscount = false,
    this.isTotal = false,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final labelColor = isTotal
        ? context.foreground
        : (isDiscount ? context.success : context.mutedForeground);
    final valueColor = isTotal
        ? context.primary
        : (isDiscount ? context.success : context.foreground);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              color: labelColor,
              fontWeight: isTotal || isDiscount
                  ? FontWeight.w900
                  : FontWeight.w700,
              fontSize: isTotal ? 14.5 : 12.5,
              fontFamily: 'Cairo',
            ),
          ),
        ),
        const SizedBox(width: 10),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              color: valueColor,
              fontWeight: FontWeight.w900,
              fontSize: isTotal ? 17.5 : 13,
              fontFamily: 'Cairo',
            ),
          ),
        ),
      ],
    );
  }
}

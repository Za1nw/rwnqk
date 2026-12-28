import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/routing/app_nav.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/utils/app_checkout_utils.dart';
import 'package:rwnaqk_frontend/core/utils/app_money_utils.dart';
import 'package:rwnaqk_frontend/core/widgets/app_button.dart';
import 'package:rwnaqk_frontend/core/widgets/common/app_empty_state.dart';
import 'package:rwnaqk_frontend/core/widgets/common/operational_banner_card.dart';
import 'package:rwnaqk_frontend/core/widgets/feedback/app_toast.dart';
import 'package:rwnaqk_frontend/core/services/auth/providers/auth_session_providers.dart';
import 'package:rwnaqk_frontend/core/services/firebase/firebase_providers.dart';
import 'package:rwnaqk_frontend/modules/cart/providers/cart_providers.dart';
import 'package:rwnaqk_frontend/modules/cart/widgets/cart_checkout_stepper.dart';
import 'package:rwnaqk_frontend/modules/cart/widgets/cart_total_bar.dart';
import 'package:rwnaqk_frontend/modules/cart/widgets/mini_item_price_tile.dart';
import 'package:rwnaqk_frontend/modules/cart/widgets/payment_contact_section.dart';
import 'package:rwnaqk_frontend/modules/cart/widgets/payment_items_header.dart';
import 'package:rwnaqk_frontend/modules/cart/widgets/payment_method_section.dart';
import 'package:rwnaqk_frontend/modules/cart/widgets/payment_receipt_upload_card.dart';
import 'package:rwnaqk_frontend/modules/checkout/providers/checkout_providers.dart';
import 'package:rwnaqk_frontend/modules/checkout/providers/payment_methods_provider.dart';
import 'package:rwnaqk_frontend/modules/customer/data/models/shipping_address.dart';
import 'package:rwnaqk_frontend/modules/customer/providers/addresses_providers.dart';
import 'package:rwnaqk_frontend/routes/app_routes.dart';

/// شاشة إتمام الطلب والدفع (Checkout & Payment Screen)
/// معتمدة كلياً على Riverpod 3.5.0 وخالية تماماً من GetX
class PaymentScreen extends ConsumerStatefulWidget {
  const PaymentScreen({super.key});

  @override
  ConsumerState<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends ConsumerState<PaymentScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final session = ref.read(authSessionProvider);
      if (!session.isAuthenticated || session.isGuest) return;
      ref.read(paymentMethodsProvider.notifier).loadPaymentMethods();
      final address =
          ref.read(selectedAddressProvider) ?? ref.read(defaultAddressProvider);
      final addrId = int.tryParse(address?.id.trim() ?? '');
      if (addrId != null && addrId > 0) {
        ref
            .read(cartQuoteProvider.notifier)
            .ensureFreshQuote(addressId: addrId);
      }
    });
  }

  Future<void> _pickReceipt() async {
    try {
      final rc = ref.read(remoteConfigProvider);
      final maxDim = rc.receiptUploadMaxDimension.toDouble();
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: ImageSource.gallery,
        // Resize and recompress on-device before the file reaches the uploader.
        maxWidth: maxDim,
        maxHeight: maxDim,
        imageQuality: rc.receiptUploadQuality,
      );
      if (picked != null && mounted) {
        await ref
            .read(checkoutFlowProvider.notifier)
            .setReceiptImage(File(picked.path));
      }
    } catch (e) {
      AppToast.error(
        Tk.cartPaymentPickReceiptError.tr,
        title: Tk.commonError.tr,
      );
    }
  }

  bool _validatePrerequisites({
    required CartState cart,
    required CartQuoteState quote,
    required ShippingAddress? address,
    required CheckoutState checkout,
    required PaymentMethodsState paymentMethods,
  }) {
    if (cart.isEmpty) {
      AppToast.warning(
        Tk.cartValidationCartEmpty.tr,
        title: Tk.cartValidationCartTitle.tr,
      );
      return false;
    }

    if (address == null || address.isEmpty) {
      AppToast.warning(
        Tk.cartValidationShippingMissing.tr,
        title: Tk.cartValidationShippingTitle.tr,
      );
      return false;
    }

    final addrId = int.tryParse(address.id.trim());
    final itemsKey = CartQuoteNotifier.buildItemsKey(cart.items);
    if (addrId == null ||
        addrId <= 0 ||
        !quote.matchesContext(addressId: addrId, itemsKey: itemsKey)) {
      AppToast.warning(
        'جاري تحديث عرض السعر من الخادم أو لم يكتمل بعد. يرجى الانتظار أو إعادة المحاولة.',
        title: 'عرض السعر غير جاهز',
      );
      return false;
    }

    if (!paymentMethods.isLoaded) {
      AppToast.warning(
        paymentMethods.errorMessage ??
            'يرجى الانتظار حتى تكتمل بيانات طرق الدفع من الخادم.',
        title: 'بيانات الدفع غير جاهزة',
      );
      return false;
    }

    final codAllowed =
        quote.cashOnDeliveryAllowed && paymentMethods.isCodAllowed;
    if (!checkout.isWalletPayment && !codAllowed) {
      AppToast.warning(
        quote.codDisabledReason ??
            paymentMethods.codDisabledReason ??
            'الدفع عند الاستلام غير متاح لهذا الحساب حالياً.',
        title: 'الدفع عند الاستلام غير متاح',
      );
      return false;
    }

    if (checkout.isWalletPayment && !paymentMethods.hasActiveWallets) {
      AppToast.warning(
        paymentMethods.walletDisabledReason ??
            'لا توجد محافظ إلكترونية نشطة متاحة حالياً.',
        title: 'المحافظ غير متاحة',
      );
      return false;
    }

    if (checkout.isWalletPayment &&
        !quote.isCustomCoordination &&
        !checkout.hasUploadedReceipt) {
      AppToast.warning(
        checkout.isReceiptUploading
            ? 'يرجى الانتظار حتى يكتمل رفع الإيصال.'
            : (checkout.receiptUploadError ??
                  'يرجى رفع صورة سند أو إشعار التحويل قبل المتابعة.'),
        title: checkout.isReceiptUploading
            ? 'جاري رفع الإيصال'
            : 'سند التحويل مطلوب',
      );
      return false;
    }

    return true;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final cart = ref.watch(cartProvider);
    final quote = ref.watch(cartQuoteProvider);
    final checkout = ref.watch(checkoutFlowProvider);
    final checkoutNotifier = ref.read(checkoutFlowProvider.notifier);
    final paymentMethods = ref.watch(paymentMethodsProvider);
    final address =
        ref.watch(selectedAddressProvider) ?? ref.watch(defaultAddressProvider);
    final contact = ref.watch(customerContactInfoProvider);
    final checkoutDisabled = ref.watch(
      remoteConfigProvider.select((c) => c.maintenanceCheckoutOnlyDisabled),
    );

    final codAllowed =
        !quote.isCustomCoordination &&
        quote.cashOnDeliveryAllowed &&
        (!paymentMethods.isLoaded || paymentMethods.isCodAllowed);
    final codDisabledReason = quote.isCustomCoordination
        ? (quote.codDisabledMessage ?? Tk.cartCustomCoordCodDisabled.tr)
        : (quote.codDisabledMessage ?? paymentMethods.codDisabledReason);

    if (!codAllowed &&
        checkout.paymentMethodId == 'cod' &&
        paymentMethods.isWalletMethodEnabled) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            ref.read(checkoutFlowProvider).paymentMethodId == 'cod') {
          ref.read(checkoutFlowProvider.notifier).setPaymentMethod('wallet');
        }
      });
    }

    ref.listen<CartQuoteState>(cartQuoteProvider, (_, next) {
      if ((!next.cashOnDeliveryAllowed || next.isCustomCoordination) &&
          ref.read(checkoutFlowProvider).paymentMethodId == 'cod' &&
          ref.read(paymentMethodsProvider).isWalletMethodEnabled) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            ref.read(checkoutFlowProvider.notifier).setPaymentMethod('wallet');
          }
        });
      }
    });

    ref.listen<PaymentMethodsState>(paymentMethodsProvider, (_, next) {
      if (next.isLoaded &&
          !next.isCodAllowed &&
          ref.read(checkoutFlowProvider).paymentMethodId == 'cod' &&
          next.isWalletMethodEnabled) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            ref.read(checkoutFlowProvider.notifier).setPaymentMethod('wallet');
          }
        });
      }
    });

    final addrId = int.tryParse(address?.id.trim() ?? '');
    final itemsKey = CartQuoteNotifier.buildItemsKey(cart.items);
    final quoteMatches =
        addrId != null &&
        addrId > 0 &&
        quote.matchesContext(addressId: addrId, itemsKey: itemsKey);

    final subtotal = quote.isValid ? quote.subtotal : cart.subtotal;
    final productDiscount = quote.isValid ? quote.productDiscountTotal : 0.0;
    final netSubtotal = quote.isValid ? quote.netSubtotal : cart.subtotal;
    final finalTotal = quote.isValid
        ? quote.grandTotal
        : (netSubtotal + quote.shippingFee - quote.discountAmount);

    final isWallet = checkout.isWalletPayment;
    final isCustomCoord = quote.isCustomCoordination;
    final hasUploadedReceipt = checkout.hasUploadedReceipt;
    final selectedDelivery = quote.selectedDeliveryType;
    final shippingTitle = isCustomCoord
        ? 'التوصيل بالتنسيق الخاص'
        : (selectedDelivery?.displayName ?? 'التوصيل المحدد');

    final canCheckout =
        !checkoutDisabled &&
        cart.isNotEmpty &&
        address != null &&
        !address.isEmpty &&
        quoteMatches &&
        paymentMethods.isLoaded &&
        (isWallet ? paymentMethods.hasActiveWallets : codAllowed) &&
        (!isCustomCoord || checkout.customCoordinationAccepted) &&
        (!isWallet || isCustomCoord || hasUploadedReceipt);

    String? helper;
    if (checkoutDisabled) {
      helper = 'إتمام الطلبات متوقف مؤقتاً للصيانة';
    } else if (!quoteMatches) {
      helper = 'جاري مزامنة التسعير مع الخادم...';
    } else if (!paymentMethods.isLoaded) {
      helper = 'جاري تحميل طرق الدفع...';
    } else if (isWallet && !isCustomCoord && !hasUploadedReceipt) {
      helper = checkout.isReceiptUploading
          ? 'جاري رفع الإيصال ${(checkout.receiptUploadProgress * 100).round()}%'
          : (checkout.receiptUploadError ?? 'يرجى إرفاق صورة السند للمتابعة');
    } else if (isCustomCoord) {
      helper = 'رسوم التوصيل غير مضافة؛ ستتواصل الإدارة معك بشأن منطقتك';
    } else if (quote.discountAmount > 0) {
      helper = 'شامل الخصم (${quote.couponCode ?? "كوبون"})';
    } else {
      helper = AppCheckoutUtils.inlineSummary([
        shippingTitle,
        checkout.paymentMethodLabel,
      ]);
    }

    return Scaffold(
      backgroundColor: context.background,
      bottomNavigationBar: CartTotalBar(
        total: finalTotal,
        enabled: canCheckout && !checkout.isSubmitting,
        totalLabel: isCustomCoord ? 'صافي المنتجات مؤقتاً' : Tk.cartTotal.tr,
        helperText: helper,
        checkoutText: 'مراجعة وتأكيد الطلب',
        checkoutIcon: Icons.arrow_back_rounded,
        buttonWidth: 175,
        onCheckout: () {
          if (_validatePrerequisites(
            cart: cart,
            quote: quote,
            address: address,
            checkout: checkout,
            paymentMethods: paymentMethods,
          )) {
            AppNav.toNamed(AppRoutes.orderConfirmation);
          }
        },
      ),
      body: SafeArea(
        child: cart.isEmpty
            ? _PaymentEmptyState(onBack: () => Navigator.of(context).pop())
            : Column(
                children: [
                  // Custom Top Header
                  _buildTopBar(context, cart.totalQuantity),

                  // المرحلة الثالثة: الدفع
                  const CartCheckoutStepper(currentStep: 3),

                  // Scrollable content
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final w = constraints.maxWidth;
                        final hPadding = w >= 900
                            ? 28.0
                            : (w >= 520 ? 22.0 : 16.0);
                        final isWide = w >= 840;

                        Widget buildPaymentSection() {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const OperationalBannerCard(
                                placement: 'checkout',
                              ),
                              _PaymentShippingSummary(
                                address: address?.formatted ?? '',
                                delivery:
                                    quote.selectedDeliveryType?.displayName ??
                                    (quote.isCustomCoordination
                                        ? 'التوصيل بالتنسيق الخاص'
                                        : 'لم يحدد'),
                                onChange: () =>
                                    AppNav.toNamed(AppRoutes.shipping),
                              ),
                              const SizedBox(height: 16),
                              PaymentMethodSection(
                                titleText: '3. ${Tk.cartPaymentMethod.tr}',
                                cashTitle: Tk.cartPaymentCodTitle.tr,
                                cashSubtitle: Tk.cartPaymentCodSubtitle.tr,
                                walletTitle: Tk.cartPaymentWalletTitle.tr,
                                walletSubtitle: Tk.cartPaymentWalletSubtitle.tr,
                                receiverNameLabel:
                                    Tk.cartPaymentReceiverName.tr,
                                walletNumberLabel:
                                    Tk.cartPaymentWalletNumber.tr,
                                walletAccounts: paymentMethods.walletAccounts,
                                selectedId: checkout.paymentMethodId,
                                onChanged: checkoutNotifier.setPaymentMethod,
                                selectedWalletAccountIndex:
                                    checkout.selectedWalletAccountIndex,
                                onWalletAccountChanged:
                                    checkoutNotifier.selectWalletAccount,
                                codEnabled: codAllowed,
                                codDisabledReason: codDisabledReason,
                                walletEnabled:
                                    paymentMethods.isWalletMethodEnabled,
                                walletDisabledReason:
                                    paymentMethods.walletDisabledReason,
                                isLoadingMethods: paymentMethods.isLoading,
                                methodsErrorMessage: paymentMethods.hasError
                                    ? paymentMethods.errorMessage
                                    : null,
                                onRetryLoadMethods: () => ref
                                    .read(paymentMethodsProvider.notifier)
                                    .loadPaymentMethods(forceRefresh: true),
                                infoMessage: checkout.isWalletPayment
                                    ? (isCustomCoord
                                          ? 'يُطلب رفع إيصال التحويل لاحقاً بعد تحديد رسوم التوصيل والموافقة عليها.'
                                          : Tk.cartPaymentWalletInfoMessage.tr)
                                    : Tk.cartPaymentCodInfoMessage.tr,
                              ),
                              if (checkout.isWalletPayment && !isCustomCoord)
                                Padding(
                                  padding: const EdgeInsets.only(top: 16.0),
                                  child: PaymentReceiptUploadCard(
                                    imageFile: checkout.receiptImage,
                                    isUploaded: checkout.hasUploadedReceipt,
                                    isUploading: checkout.isReceiptUploading,
                                    uploadProgress:
                                        checkout.receiptUploadProgress,
                                    uploadError: checkout.receiptUploadError,
                                    onPickImage: _pickReceipt,
                                    onRetryUpload:
                                        checkoutNotifier.uploadReceipt,
                                    onRemoveImage:
                                        checkoutNotifier.clearReceipt,
                                  ),
                                )
                              else if (checkout.isWalletPayment &&
                                  isCustomCoord)
                                Container(
                                  width: double.infinity,
                                  margin: const EdgeInsets.only(top: 14),
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: context.warning.withValues(
                                      alpha: isDark ? 0.14 : 0.08,
                                    ),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: context.warning.withValues(
                                        alpha: 0.35,
                                      ),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.schedule_send_rounded,
                                        size: 18,
                                        color: context.warning,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          'لا يلزم رفع إيصال التحويل الآن؛ بعد مراجعة العنوان واقتراح رسوم التوصيل وموافقتك عليها يمكنك رفع الإيصال من صفحة تفاصيل الطلب.',
                                          style: TextStyle(
                                            color: context.foreground,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            fontFamily: 'Cairo',
                                            height: 1.35,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          );
                        }

                        Widget buildSummaryColumn() {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              PaymentContactSection(
                                lines: contact.lines,
                                onEdit: () =>
                                    AppNav.toNamed(AppRoutes.editProfile),
                              ),
                              const SizedBox(height: 16),
                              PaymentItemsHeader(
                                title: Tk.cartPaymentItems.tr,
                                count: cart.totalQuantity,
                              ),
                              const SizedBox(height: 10),
                              _buildItemsPreviewCard(context, cart),
                              const SizedBox(height: 16),
                              _buildSecurityBanner(context),
                              const SizedBox(height: 18),
                              _PaymentSummaryCard(
                                subtotal: subtotal,
                                productDiscount: productDiscount,
                                hasCoupon: quote.discountAmount > 0,
                                couponCode: quote.couponCode ?? '',
                                couponDiscountAmount: quote.discountAmount,
                                shippingFeeText: isCustomCoord
                                    ? 'يُحدد بعد التنسيق'
                                    : (quote.shippingFee <= 0
                                          ? 'مجاني'
                                          : AppMoneyUtils.riyal(
                                              quote.shippingFee,
                                            )),
                                shippingFee: quote.shippingFee,
                                total: finalTotal,
                                shippingTitle: shippingTitle,
                                paymentMethod: checkout.paymentMethodLabel,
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
                                      key: const ValueKey(
                                        'payment_wide_layout',
                                      ),
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Expanded(
                                          flex: 6,
                                          child: buildPaymentSection(),
                                        ),
                                        const SizedBox(width: 18),
                                        Expanded(
                                          flex: 5,
                                          child: buildSummaryColumn(),
                                        ),
                                      ],
                                    )
                                  : Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        buildPaymentSection(),
                                        const SizedBox(height: 16),
                                        buildSummaryColumn(),
                                        const SizedBox(height: 30),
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

  /// Top Bar with back button to Cart
  Widget _buildTopBar(BuildContext context, int count) {
    final isDark = context.isDark;

    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 16, 10),
      decoration: BoxDecoration(
        color: context.card,
        border: Border(bottom: BorderSide(color: context.border, width: 1.0)),
      ),
      child: Row(
        children: [
          // Back button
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

          // Title
          Expanded(
            child: Text(
              Tk.cartPaymentTitle.tr,
              style: TextStyle(
                color: context.foreground,
                fontSize: 18,
                fontWeight: FontWeight.w900,
                fontFamily: 'Cairo',
              ),
            ),
          ),

          // Items count pill
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(
              color: context.primary.withValues(alpha: isDark ? 0.15 : 0.10),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '$count عناصر',
              style: TextStyle(
                color: context.primary,
                fontWeight: FontWeight.w800,
                fontSize: 11.5,
                fontFamily: 'Cairo',
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Security Trust Banner
  Widget _buildSecurityBanner(BuildContext context) {
    final isDark = context.isDark;

    return Container(
      width: double.infinity,
      padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: context.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.border, width: 1.1),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: context.primary.withValues(alpha: isDark ? 0.12 : 0.08),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.verified_user_rounded,
              color: context.primary,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  Tk.cartPaymentReviewTitle.tr,
                  style: TextStyle(
                    color: context.foreground,
                    fontWeight: FontWeight.w900,
                    fontSize: 13.5,
                    fontFamily: 'Cairo',
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  Tk.cartPaymentReviewSubtitle.tr,
                  style: TextStyle(
                    color: context.mutedForeground,
                    fontWeight: FontWeight.w600,
                    fontSize: 11.5,
                    fontFamily: 'Cairo',
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Order Items Preview Card
  Widget _buildItemsPreviewCard(BuildContext context, CartState cart) {
    return Container(
      decoration: BoxDecoration(
        color: context.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.border, width: 1.1),
      ),
      padding: const EdgeInsets.all(8),
      child: Column(
        children: [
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
              Divider(height: 1, thickness: 1, color: context.border),
          ],
        ],
      ),
    );
  }
}

class _PaymentSummaryCard extends StatelessWidget {
  final double subtotal;
  final double productDiscount;
  final bool hasCoupon;
  final String couponCode;
  final double couponDiscountAmount;
  final String shippingFeeText;
  final double shippingFee;
  final double total;
  final String shippingTitle;
  final String paymentMethod;
  final bool isCustomCoordination;

  const _PaymentSummaryCard({
    required this.subtotal,
    this.productDiscount = 0.0,
    required this.hasCoupon,
    required this.couponCode,
    required this.couponDiscountAmount,
    required this.shippingFeeText,
    required this.shippingFee,
    required this.total,
    required this.shippingTitle,
    required this.paymentMethod,
    this.isCustomCoordination = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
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
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(
                  Icons.receipt_long_rounded,
                  size: 18,
                  color: context.primary,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                Tk.cartPaymentSummary.tr,
                style: TextStyle(
                  color: context.foreground,
                  fontWeight: FontWeight.w900,
                  fontSize: 15,
                  fontFamily: 'Cairo',
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // Subtotal
          _SummaryRow(
            label: Tk.cartSubtotal.tr,
            value: AppMoneyUtils.riyal(subtotal),
            isDark: isDark,
          ),

          // Product Discount if any
          if (productDiscount > 0) ...[
            const SizedBox(height: 8),
            _SummaryRow(
              label: 'خصم المنتجات',
              value: '- ${AppMoneyUtils.riyal(productDiscount)}',
              isHighlight: true,
              isDark: isDark,
            ),
          ],

          // Coupon Discount if active
          if (hasCoupon) ...[
            const SizedBox(height: 8),
            _SummaryRow(
              label: 'خصم الكوبون ($couponCode)',
              value: '- ${AppMoneyUtils.riyal(couponDiscountAmount)}',
              isHighlight: true,
              isDark: isDark,
            ),
          ],

          const SizedBox(height: 8),

          // Shipping details
          _SummaryRow(
            label: Tk.cartPaymentShipping.tr,
            value: isCustomCoordination
                ? 'تتواصل الإدارة معك لتحديدها'
                : AppCheckoutUtils.inlineSummary([
                    shippingTitle,
                    shippingFeeText,
                  ]),
            isHighlight: !isCustomCoordination && shippingFee <= 0,
            isDark: isDark,
          ),

          const SizedBox(height: 8),

          // Payment method
          _SummaryRow(
            label: Tk.cartPaymentMethod.tr,
            value: paymentMethod,
            isDark: isDark,
          ),

          const SizedBox(height: 12),

          Divider(height: 1, thickness: 1, color: context.border),

          const SizedBox(height: 12),

          // Final Total
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: context.primary.withValues(alpha: isDark ? 0.12 : 0.06),
              borderRadius: BorderRadius.circular(12),
            ),
            child: _SummaryRow(
              label: isCustomCoordination
                  ? 'صافي المنتجات مؤقتاً (دون التوصيل)'
                  : Tk.cartPaymentFinalTotal.tr,
              value: AppMoneyUtils.riyal(total),
              emphasize: true,
              isDark: isDark,
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  final String label;
  final String value;
  final bool emphasize;
  final bool isHighlight;
  final bool isDark;

  const _SummaryRow({
    required this.label,
    required this.value,
    this.emphasize = false,
    this.isHighlight = false,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    Color color;
    Color valueColor;

    if (emphasize) {
      color = context.foreground;
      valueColor = context.primary;
    } else if (isHighlight) {
      color = context.success;
      valueColor = context.success;
    } else {
      color = context.mutedForeground;
      valueColor = context.foreground;
    }

    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              color: color,
              fontWeight: emphasize
                  ? FontWeight.w900
                  : (isHighlight ? FontWeight.w800 : FontWeight.w700),
              fontSize: emphasize ? 14.5 : 12.5,
              fontFamily: 'Cairo',
            ),
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              color: valueColor,
              fontWeight: FontWeight.w900,
              fontSize: emphasize ? 17 : 13,
              fontFamily: 'Cairo',
            ),
          ),
        ),
      ],
    );
  }
}

class _PaymentShippingSummary extends StatelessWidget {
  const _PaymentShippingSummary({
    required this.address,
    required this.delivery,
    required this.onChange,
  });
  final String address;
  final String delivery;
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: context.card,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: context.border),
    ),
    child: Row(
      children: [
        Icon(Icons.local_shipping_outlined, color: context.primary),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                delivery,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: context.foreground,
                  fontWeight: FontWeight.w800,
                  fontFamily: 'Cairo',
                ),
              ),
              Text(
                address.isEmpty ? 'عنوان التوصيل' : address,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: context.mutedForeground,
                  fontSize: 11,
                  fontFamily: 'Cairo',
                ),
              ),
            ],
          ),
        ),
        TextButton(onPressed: onChange, child: const Text('تغيير')),
      ],
    ),
  );
}

class _PaymentEmptyState extends StatelessWidget {
  final VoidCallback onBack;

  const _PaymentEmptyState({required this.onBack});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppEmptyState(
              icon: Icons.shopping_bag_outlined,
              title: Tk.cartPaymentNoItemsTitle.tr,
              subtitle: Tk.cartPaymentNoItemsSubtitle.tr,
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: 170,
              child: AppButton(
                text: Tk.cartPaymentBackToCart.tr,
                onPressed: onBack,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

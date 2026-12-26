import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/routing/app_nav.dart';
import 'package:rwnaqk_frontend/core/services/auth/providers/auth_session_providers.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/utils/app_money_utils.dart';
import 'package:rwnaqk_frontend/modules/cart/data/models/cart_quote_model.dart';
import 'package:rwnaqk_frontend/modules/cart/providers/cart_providers.dart';
import 'package:rwnaqk_frontend/modules/cart/widgets/address_picker_sheet.dart';
import 'package:rwnaqk_frontend/modules/cart/widgets/address_section.dart';
import 'package:rwnaqk_frontend/modules/cart/widgets/cart_checkout_stepper.dart';
import 'package:rwnaqk_frontend/modules/cart/widgets/cart_total_bar.dart';
import 'package:rwnaqk_frontend/modules/checkout/providers/checkout_providers.dart';
import 'package:rwnaqk_frontend/modules/customer/providers/addresses_providers.dart';
import 'package:rwnaqk_frontend/modules/customer/data/models/shipping_address.dart';
import 'package:rwnaqk_frontend/routes/app_routes.dart';

/// المرحلة الثانية: اختيار عنوان التوصيل ونوع الخدمة.
class ShippingScreen extends ConsumerStatefulWidget {
  const ShippingScreen({super.key});

  @override
  ConsumerState<ShippingScreen> createState() => _ShippingScreenState();
}

class _ShippingScreenState extends ConsumerState<ShippingScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref
          .read(checkoutFlowProvider.notifier)
          .setCustomCoordinationAccepted(false);
      final session = ref.read(authSessionProvider);
      if (!session.isAuthenticated || session.isGuest) return;
      unawaited(
        ref.read(addressesProvider.notifier).loadAddresses().catchError((
          Object error,
        ) {
          debugPrint('[ShippingScreen] Failed to load addresses: $error');
          return const <ShippingAddress>[];
        }),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final cart = ref.watch(cartProvider);
    final quote = ref.watch(cartQuoteProvider);
    final addresses = ref.watch(addressesProvider);
    final checkout = ref.watch(checkoutFlowProvider);
    final accountPhone = ref.watch(customerContactInfoProvider).phone;
    final address =
        ref.watch(selectedAddressProvider) ?? ref.watch(defaultAddressProvider);
    final addressId = int.tryParse(address?.id.trim() ?? '');
    final options = quote.deliveryOptions;
    final companies = quote.deliveryCompanies;
    final selected = quote.deliveryOptions
        .cast<CartDeliveryOptionModel?>()
        .firstWhere(
          (option) => option?.code == quote.deliveryTypeCode,
          orElse: () => quote.selectedDeliveryType,
        );
    final hasSelection =
        selected != null &&
        options.any((option) => option.code == selected.code);
    final canContinue =
        cart.isNotEmpty &&
        addressId != null &&
        addressId > 0 &&
        quote.isValid &&
        (quote.isCustomCoordination
            ? checkout.customCoordinationAccepted
            : hasSelection);

    final netProducts = quote.isValid ? quote.netSubtotal : cart.subtotal;
    final couponDiscount = quote.isValid ? quote.discountAmount : 0.0;
    final estimate = quote.isValid
        ? quote.grandTotal
        : (netProducts - couponDiscount).clamp(0.0, double.infinity);

    return Scaffold(
      backgroundColor: context.background,
      bottomNavigationBar: CartTotalBar(
        total: estimate,
        enabled: canContinue && !quote.isLoading,
        totalLabel: quote.isCustomCoordination
            ? Tk.cartShippingTempNetSubtotal.tr
            : (quote.isValid
                  ? Tk.cartShippingEstimatedTotal.tr
                  : Tk.cartShippingNetSubtotal.tr),
        helperText: quote.isCustomCoordination
            ? Tk.cartShippingCustomCoordHelper.tr
            : (quote.isValid
                  ? Tk.cartShippingQuotePreviewHelper.tr
                  : Tk.cartShippingSelectAddressHelper.tr),
        checkoutText: Tk.cartShippingContinueToPayment.tr,
        checkoutIcon: Icons.arrow_forward_rounded,
        onCheckout: () {
          if (canContinue) AppNav.toNamed(AppRoutes.payment);
        },
      ),
      body: SafeArea(
        child: Column(
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1120),
                child: _ShippingHeader(
                  onBack: () => Navigator.of(context).maybePop(),
                ),
              ),
            ),
            const CartCheckoutStepper(currentStep: 2),
            if (quote.isLoading) const LinearProgressIndicator(minHeight: 2),
            Expanded(
              child: cart.isEmpty
                  ? const Center(child: Text('السلة فارغة'))
                  : LayoutBuilder(
                      builder: (context, constraints) {
                        final w = constraints.maxWidth;
                        final hPadding = w >= 900
                            ? 28.0
                            : (w >= 520 ? 22.0 : 16.0);
                        final isWide = w >= 760;

                        Widget buildAddressCard() {
                          return AddressSection(
                            title: 'عنوان التوصيل',
                            address: address?.formatted ?? '',
                            contactPhone: address?.resolveDeliveryPhone(
                              accountPhone,
                            ),
                            contactPhoneHint: address == null
                                ? null
                                : (address.hasDedicatedPhone
                                      ? 'رقم العنوان'
                                      : 'رقم التواصل'),
                            actionLabel: 'تغيير',
                            onEdit: () => AddressPickerSheet.show(
                              context,
                              ref,
                              accountPhone: accountPhone,
                            ),
                            allowAddWhenEmpty: true,
                            emptyHint: 'اختر عنوان التوصيل أو أضف عنواناً',
                          );
                        }

                        Widget buildDeliveryOptionsSection() {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _SectionTitle(
                                title: quote.isCustomCoordination
                                    ? 'خدمة التوصيل إلى منطقتك'
                                    : 'شركات التوصيل وأنواع الخدمة',
                              ),
                              const SizedBox(height: 10),
                              if ((quote.deliveryNotice?.trim().isNotEmpty ??
                                      false) ||
                                  quote.isInterGovernorate) ...[
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: context.warning.withValues(
                                      alpha: context.isDark ? 0.14 : 0.08,
                                    ),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: context.warning.withValues(
                                        alpha: 0.35,
                                      ),
                                    ),
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Icon(
                                        Icons.local_shipping_outlined,
                                        size: 18,
                                        color: context.warning,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          (quote.deliveryNotice
                                                      ?.trim()
                                                      .isNotEmpty ??
                                                  false)
                                              ? quote.deliveryNotice!.trim()
                                              : Tk
                                                    .cartInterGovernorateNotice
                                                    .tr,
                                          style: TextStyle(
                                            color: context.foreground,
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w700,
                                            fontFamily: 'Cairo',
                                            height: 1.4,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 10),
                              ],
                              if (addressId == null || addressId <= 0)
                                const _NoticeCard(
                                  message:
                                      'حدد عنواناً صالحاً لعرض خيارات التوصيل.',
                                )
                              else if (quote.isCustomCoordination) ...[
                                _CustomCoordinationCard(
                                  city: address?.city ?? '',
                                  checked: checkout.customCoordinationAccepted,
                                  onChanged: (value) => ref
                                      .read(checkoutFlowProvider.notifier)
                                      .setCustomCoordinationAccepted(value),
                                ),
                                if (options.isNotEmpty) ...[
                                  const SizedBox(height: 16),
                                  const _SectionTitle(
                                    title:
                                        'أو اختر خيار توصيل ثابت متاح يدوياً',
                                  ),
                                  const SizedBox(height: 8),
                                  _CarrierGroupedList(
                                    companies: companies,
                                    selected: selected,
                                    netSubtotal: netProducts,
                                    onSelect: (option) => ref
                                        .read(cartQuoteProvider.notifier)
                                        .selectDeliveryType(
                                          option,
                                          addressId: addressId,
                                        ),
                                  ),
                                ],
                              ] else if (quote.isFailed)
                                _RetryCard(
                                  message:
                                      quote.errorMessage ??
                                      'تعذر تحميل خيارات التوصيل.',
                                  onRetry: () => ref
                                      .read(cartQuoteProvider.notifier)
                                      .ensureFreshQuote(addressId: addressId),
                                )
                              else if (companies.isEmpty && !quote.isLoading)
                                const _NoticeCard(
                                  message:
                                      'لا توجد شركات توصيل تغطي هذا العنوان حالياً.',
                                )
                              else
                                _CarrierGroupedList(
                                  companies: companies,
                                  selected: selected,
                                  netSubtotal: netProducts,
                                  onSelect: (option) => ref
                                      .read(cartQuoteProvider.notifier)
                                      .selectDeliveryTypeLocally(option),
                                ),
                              if (addresses.errorMessage != null) ...[
                                const SizedBox(height: 12),
                                const _NoticeCard(
                                  message: 'تعذر تحميل العناوين المحفوظة.',
                                ),
                              ],
                            ],
                          );
                        }

                        Widget buildInvoiceCard() {
                          return _ShippingInvoice(
                            products: netProducts,
                            coupon: couponDiscount,
                            shipping:
                                quote.isValid && !quote.isCustomCoordination
                                ? quote.shippingFee
                                : null,
                            total: quote.isValid && !quote.isCustomCoordination
                                ? quote.grandTotal
                                : null,
                            isLoading: quote.isLoading,
                            isCustomCoordination: quote.isCustomCoordination,
                          );
                        }

                        return SingleChildScrollView(
                          physics: const BouncingScrollPhysics(),
                          padding: EdgeInsetsDirectional.fromSTEB(
                            hPadding,
                            12,
                            hPadding,
                            120,
                          ),
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 1120),
                              child: isWide
                                  ? Row(
                                      key: const ValueKey(
                                        'shipping_wide_layout',
                                      ),
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Expanded(
                                          flex: 6,
                                          child: buildDeliveryOptionsSection(),
                                        ),
                                        const SizedBox(width: 18),
                                        Expanded(
                                          flex: 5,
                                          child: Column(
                                            children: [
                                              buildAddressCard(),
                                              const SizedBox(height: 16),
                                              buildInvoiceCard(),
                                            ],
                                          ),
                                        ),
                                      ],
                                    )
                                  : Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        buildAddressCard(),
                                        const SizedBox(height: 20),
                                        buildDeliveryOptionsSection(),
                                        const SizedBox(height: 18),
                                        buildInvoiceCard(),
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
}

class _CarrierGroupedList extends StatelessWidget {
  const _CarrierGroupedList({
    required this.companies,
    required this.selected,
    required this.netSubtotal,
    required this.onSelect,
  });

  final List<CartDeliveryCompanyModel> companies;
  final CartDeliveryOptionModel? selected;
  final double netSubtotal;
  final ValueChanged<CartDeliveryOptionModel> onSelect;

  @override
  Widget build(BuildContext context) {
    final allOptions = <CartDeliveryOptionModel>[
      for (final company in companies) ...company.deliveryTypes,
    ];
    final cheapest = allOptions.isEmpty
        ? null
        : allOptions.reduce(
            (a, b) => a.shippingFeeFinal <= b.shippingFeeFinal ? a : b,
          );
    final fastest = allOptions.isEmpty
        ? null
        : allOptions.reduce((a, b) => _duration(a) <= _duration(b) ? a : b);

    return Column(
      children: [
        for (final company in companies) ...[
          if (!company.hasMultipleTypes && company.defaultOption != null)
            _SingleTypeCompanyCard(
              company: company,
              option: company.defaultOption!,
              selected: selected?.code == company.defaultOption!.code,
              cheapest: cheapest?.code == company.defaultOption!.code,
              fastest: fastest?.code == company.defaultOption!.code,
              netSubtotal: netSubtotal,
              onTap: () => onSelect(company.defaultOption!),
            )
          else
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: context.card,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: context.border),
                boxShadow: context.isDark
                    ? const []
                    : [
                        BoxShadow(
                          color: context.shadow.withValues(alpha: .04),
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
                      _CompanyLogo(
                        imageUrl: company.featureImage,
                        size: 34,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          company.logisticName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: context.foreground,
                            fontWeight: FontWeight.w900,
                            fontSize: 15,
                            fontFamily: 'Cairo',
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: context.border.withValues(alpha: 0.25),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          '${company.typesCount}',
                          style: TextStyle(
                            color: context.mutedForeground,
                            fontWeight: FontWeight.w800,
                            fontSize: 11,
                            fontFamily: 'Cairo',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (company.deliveryTypes.length <= 3)
                    for (final option in company.deliveryTypes)
                      _DeliveryOptionTile(
                        option: option,
                        selected: selected?.code == option.code,
                        cheapest: cheapest?.code == option.code,
                        fastest: fastest?.code == option.code,
                        netSubtotal: netSubtotal,
                        onTap: () => onSelect(option),
                      )
                  else ...[
                    if (selected != null &&
                        company.deliveryTypes.any(
                          (e) => e.code == selected!.code,
                        ))
                      _DeliveryOptionTile(
                        option: selected!,
                        selected: true,
                        cheapest: cheapest?.code == selected!.code,
                        fastest: fastest?.code == selected!.code,
                        netSubtotal: netSubtotal,
                        onTap: () =>
                            _showOptions(context, company.deliveryTypes),
                      ),
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: TextButton(
                        onPressed: () =>
                            _showOptions(context, company.deliveryTypes),
                        child: const Text('عرض جميع الأنواع'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ],
    );
  }

  static int _duration(CartDeliveryOptionModel option) =>
      option.minDuration > 0 ? option.minDuration : 1 << 30;

  void _showOptions(BuildContext context, List<CartDeliveryOptionModel> items) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: BoxDecoration(
          color: ctx.card,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        ),
        child: SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(16),
            children: [
              for (final item in items)
                _DeliveryOptionTile(
                  option: item,
                  selected: selected?.code == item.code,
                  cheapest: false,
                  fastest: false,
                  netSubtotal: netSubtotal,
                  onTap: () {
                    onSelect(item);
                    Navigator.of(ctx).pop();
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// بطاقة شركة توصيل بنوع خدمة واحد: تعرض الشركة والمدة والسعر مباشرة دون قائمة أنواع
class _SingleTypeCompanyCard extends StatelessWidget {
  const _SingleTypeCompanyCard({
    required this.company,
    required this.option,
    required this.selected,
    required this.cheapest,
    required this.fastest,
    required this.netSubtotal,
    required this.onTap,
  });

  final CartDeliveryCompanyModel company;
  final CartDeliveryOptionModel option;
  final bool selected;
  final bool cheapest;
  final bool fastest;
  final double netSubtotal;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final accent = context.primary;
    final isFree = option.shippingFeeFinal <= 0;
    final emerald = context.success;
    final duration = company.durationText.trim().isNotEmpty
        ? company.durationText.trim()
        : option.formattedDuration;

    return Semantics(
      selected: selected,
      button: true,
      label: company.logisticName,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: selected
                ? accent.withValues(alpha: isDark ? 0.14 : 0.06)
                : context.card,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected ? accent : context.border,
              width: selected ? 1.5 : 1,
            ),
            boxShadow: isDark
                ? const []
                : [
                    BoxShadow(
                      color: context.shadow.withValues(alpha: .04),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Icon(
                    selected
                        ? Icons.radio_button_checked
                        : Icons.radio_button_off,
                    color: selected ? accent : context.mutedForeground,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  _CompanyLogo(imageUrl: company.featureImage, size: 38),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              company.logisticName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: context.foreground,
                                fontWeight: FontWeight.w900,
                                fontSize: 14.5,
                                fontFamily: 'Cairo',
                                height: 1.2,
                              ),
                            ),
                            if (cheapest) const _Badge(text: 'الأوفر'),
                            if (fastest) const _Badge(text: 'الأسرع'),
                          ],
                        ),
                        if (duration.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.schedule_rounded,
                                size: 13,
                                color: context.mutedForeground,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  duration,
                                  style: TextStyle(
                                    color: context.mutedForeground,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    fontFamily: 'Cairo',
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
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: isFree ? 8 : 0,
                          vertical: isFree ? 2 : 0,
                        ),
                        decoration: isFree
                            ? BoxDecoration(
                                color: emerald.withValues(
                                  alpha: isDark ? 0.20 : 0.12,
                                ),
                                borderRadius: BorderRadius.circular(8),
                              )
                            : null,
                        child: Text(
                          isFree
                              ? 'مجاناً'
                              : AppMoneyUtils.riyal(option.shippingFeeFinal),
                          style: TextStyle(
                            color: isFree ? emerald : context.foreground,
                            fontWeight: FontWeight.w900,
                            fontSize: 13.5,
                            fontFamily: 'Cairo',
                          ),
                        ),
                      ),
                      if (option.shippingFeeOriginal > option.shippingFeeFinal)
                        Text(
                          AppMoneyUtils.riyal(option.shippingFeeOriginal),
                          style: TextStyle(
                            color: context.mutedForeground,
                            fontSize: 10.5,
                            decoration: TextDecoration.lineThrough,
                            fontFamily: 'Cairo',
                          ),
                        ),
                    ],
                  ),
                ],
              ),
              _DeliveryOfferStatusPill(
                option: option,
                netSubtotal: netSubtotal,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// شعار شركة التوصيل مع أيقونة احتياطية عند غياب الصورة أو فشل تحميلها
class _CompanyLogo extends StatelessWidget {
  const _CompanyLogo({required this.imageUrl, required this.size});

  final String imageUrl;
  final double size;

  @override
  Widget build(BuildContext context) {
    final trimmed = imageUrl.trim();
    final hasRealImage =
        trimmed.isNotEmpty && !trimmed.contains('ui-avatars.com');

    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: context.primary.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(size * 0.28),
        border: Border.all(color: context.border.withValues(alpha: 0.35)),
      ),
      child: hasRealImage
          ? Image.network(
              trimmed,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Icon(
                Icons.local_shipping_outlined,
                size: size * 0.52,
                color: context.primary,
              ),
            )
          : Icon(
              Icons.local_shipping_outlined,
              size: size * 0.52,
              color: context.primary,
            ),
    );
  }
}

class _DeliveryOptionTile extends StatelessWidget {
  const _DeliveryOptionTile({
    required this.option,
    required this.selected,
    required this.cheapest,
    required this.fastest,
    required this.netSubtotal,
    required this.onTap,
  });
  final CartDeliveryOptionModel option;
  final bool selected;
  final bool cheapest;
  final bool fastest;
  final double netSubtotal;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final accent = context.primary;
    final isFree = option.shippingFeeFinal <= 0;
    final emerald = context.success;

    return Semantics(
      selected: selected,
      button: true,
      label: option.displayName,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: selected
                ? accent.withValues(alpha: isDark ? 0.12 : 0.06)
                : (isDark
                      ? context.muted.withValues(alpha: 0.25)
                      : context.background),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? accent : context.border,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Icon(
                      selected
                          ? Icons.radio_button_checked
                          : Icons.radio_button_off,
                      color: selected ? accent : context.mutedForeground,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              option.displayName,
                              style: TextStyle(
                                color: context.foreground,
                                fontWeight: FontWeight.w900,
                                fontSize: 13.5,
                                fontFamily: 'Cairo',
                                height: 1.2,
                              ),
                            ),
                            if (cheapest) const _Badge(text: 'الأوفر'),
                            if (fastest) const _Badge(text: 'الأسرع'),
                          ],
                        ),
                        if (option.formattedDuration.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.schedule_rounded,
                                size: 13,
                                color: context.mutedForeground,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  option.formattedDuration,
                                  style: TextStyle(
                                    color: context.mutedForeground,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    fontFamily: 'Cairo',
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
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: isFree ? 8 : 0,
                          vertical: isFree ? 2 : 0,
                        ),
                        decoration: isFree
                            ? BoxDecoration(
                                color: emerald.withValues(
                                  alpha: isDark ? 0.20 : 0.12,
                                ),
                                borderRadius: BorderRadius.circular(8),
                              )
                            : null,
                        child: Text(
                          isFree
                              ? 'مجاناً'
                              : AppMoneyUtils.riyal(option.shippingFeeFinal),
                          style: TextStyle(
                            color: isFree ? emerald : context.foreground,
                            fontWeight: FontWeight.w900,
                            fontSize: 13,
                            fontFamily: 'Cairo',
                          ),
                        ),
                      ),
                      if (option.shippingFeeOriginal > option.shippingFeeFinal)
                        Text(
                          AppMoneyUtils.riyal(option.shippingFeeOriginal),
                          style: TextStyle(
                            color: context.mutedForeground,
                            fontSize: 10.5,
                            decoration: TextDecoration.lineThrough,
                            fontFamily: 'Cairo',
                          ),
                        ),
                    ],
                  ),
                ],
              ),
              _DeliveryOfferStatusPill(
                option: option,
                netSubtotal: netSubtotal,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DeliveryOfferStatusPill extends StatelessWidget {
  const _DeliveryOfferStatusPill({
    required this.option,
    required this.netSubtotal,
  });

  final CartDeliveryOptionModel option;
  final double netSubtotal;

  @override
  Widget build(BuildContext context) {
    final threshold = option.offerMinGrossSubtotal ?? 0;
    if (!option.isOfferEligible || threshold <= 0) {
      return const SizedBox.shrink();
    }

    final isDark = context.isDark;
    final unlocked = option.offerApplied || netSubtotal >= threshold;
    final remaining = (threshold - netSubtotal).clamp(0.0, threshold);
    final progress = (netSubtotal / threshold).clamp(0.0, 1.0);
    final customMessage = option.offerMessage?.trim();

    final text = unlocked
        ? ((customMessage != null && customMessage.isNotEmpty)
              ? customMessage
              : (option.shippingFeeFinal <= 0
                    ? 'توصيل مجاني مفعّل'
                    : 'تم تفعيل خصم التوصيل'))
        : 'أضف بـ ${AppMoneyUtils.riyal(remaining)} للحصول على خصم التوصيل';

    final color = unlocked ? context.success : context.warning;

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: color.withValues(alpha: isDark ? 0.14 : 0.08),
          borderRadius: BorderRadius.circular(11),
          border: Border.all(
            color: color.withValues(alpha: unlocked ? 0.35 : 0.22),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  unlocked
                      ? Icons.verified_rounded
                      : Icons.local_offer_outlined,
                  size: 14,
                  color: color,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    text,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: color,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      fontFamily: 'Cairo',
                      height: 1.25,
                    ),
                  ),
                ),
              ],
            ),
            if (!unlocked) ...[
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 4.5,
                  backgroundColor: color.withValues(alpha: 0.16),
                  valueColor: AlwaysStoppedAnimation<Color>(color),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.symmetric(vertical: 1),
    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
    decoration: BoxDecoration(
      color: context.primary.withValues(alpha: context.isDark ? .15 : .08),
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 9,
        color: context.primary,
        fontWeight: FontWeight.w800,
        fontFamily: 'Cairo',
      ),
    ),
  );
}

class _ShippingInvoice extends StatelessWidget {
  const _ShippingInvoice({
    required this.products,
    required this.coupon,
    required this.shipping,
    required this.total,
    required this.isLoading,
    required this.isCustomCoordination,
  });
  final double products;
  final double coupon;
  final double? shipping;
  final double? total;
  final bool isLoading;
  final bool isCustomCoordination;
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
        _invoiceRow(context, 'صافي المنتجات', products),
        if (coupon > 0) _invoiceRow(context, 'خصم الكوبون', -coupon),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: Text(
                'رسوم التوصيل',
                style: TextStyle(
                  color: context.mutedForeground,
                  fontFamily: 'Cairo',
                ),
              ),
            ),
            if (isLoading)
              const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            else
              Text(
                shipping == null
                    ? (isCustomCoordination
                          ? 'يحدَّد بعد تواصل الإدارة معك'
                          : 'اختر نوع التوصيل')
                    : AppMoneyUtils.riyal(shipping!),
                style: TextStyle(
                  color: context.foreground,
                  fontWeight: FontWeight.w800,
                  fontFamily: 'Cairo',
                ),
              ),
          ],
        ),
        if (total != null) ...[
          const Divider(height: 18),
          _invoiceRow(context, 'الإجمالي التقديري', total!, bold: true),
        ],
      ],
    ),
  );
  Widget _invoiceRow(
    BuildContext context,
    String label,
    double value, {
    bool bold = false,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              color: context.mutedForeground,
              fontFamily: 'Cairo',
              fontWeight: bold ? FontWeight.w900 : FontWeight.w600,
            ),
          ),
        ),
        Text(
          AppMoneyUtils.riyal(value.abs()),
          style: TextStyle(
            color: value < 0 ? context.success : context.foreground,
            fontFamily: 'Cairo',
            fontWeight: bold ? FontWeight.w900 : FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}

class _CustomCoordinationCard extends StatelessWidget {
  const _CustomCoordinationCard({
    required this.city,
    required this.checked,
    required this.onChanged,
  });

  final String city;
  final bool checked;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: context.card,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: context.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'هذا العنوان خارج نطاق التغطية المعتادة.',
          style: TextStyle(
            color: context.foreground,
            fontWeight: FontWeight.w900,
            fontFamily: 'Cairo',
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'لن نعرض رسوم توصيل غير مؤكدة. ستتواصل الإدارة معك بخصوص التوصيل إلى '
          '${city.isEmpty ? 'منطقتك' : city}، وتوضح التكلفة قبل طلب موافقتك عليها.',
          style: TextStyle(
            color: context.mutedForeground,
            fontSize: 12,
            height: 1.45,
            fontFamily: 'Cairo',
          ),
        ),
        const SizedBox(height: 8),
        Material(
          color: Colors.transparent,
          child: CheckboxListTile(
            value: checked,
            onChanged: (value) => onChanged(value ?? false),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: const Text(
              'أوافق على متابعة الطلب والتواصل معي لتحديد رسوم التوصيل قبل اعتمادها.',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ],
    ),
  );
}

class _ShippingHeader extends StatelessWidget {
  const _ShippingHeader({required this.onBack});
  final VoidCallback onBack;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.fromSTEB(10, 8, 16, 8),
    child: Row(
      children: [
        IconButton(
          onPressed: onBack,
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        Expanded(
          child: Text(
            'العنوان والتوصيل',
            style: TextStyle(
              color: context.foreground,
              fontSize: 17,
              fontWeight: FontWeight.w900,
              fontFamily: 'Cairo',
            ),
          ),
        ),
      ],
    ),
  );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title});
  final String title;
  @override
  Widget build(BuildContext context) => Text(
    title,
    style: TextStyle(
      color: context.foreground,
      fontSize: 15,
      fontWeight: FontWeight.w900,
      fontFamily: 'Cairo',
    ),
  );
}

class _NoticeCard extends StatelessWidget {
  const _NoticeCard({required this.message});
  final String message;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: context.card,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: context.border),
    ),
    child: Text(
      message,
      style: TextStyle(color: context.mutedForeground, fontFamily: 'Cairo'),
    ),
  );
}

class _RetryCard extends StatelessWidget {
  const _RetryCard({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: context.card,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: context.border),
    ),
    child: Row(
      children: [
        Expanded(
          child: Text(
            message,
            style: TextStyle(
              color: context.mutedForeground,
              fontFamily: 'Cairo',
            ),
          ),
        ),
        TextButton(onPressed: onRetry, child: const Text('إعادة المحاولة')),
      ],
    ),
  );
}

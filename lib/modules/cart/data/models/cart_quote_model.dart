/// نموذج بيانات عرض سعر السلة والتوصيل والخصومات الوارد من خادم Laravel
class CartQuoteModel {
  const CartQuoteModel({
    required this.currency,
    required this.currencySymbol,
    required this.isServiceable,
    this.deliveryCoverageType = 'standard',
    this.addressId,
    required this.items,
    this.grossSubtotal,
    required this.subtotal,
    required this.productDiscountTotal,
    required this.netSubtotal,
    this.couponCode,
    required this.couponDiscountTotal,
    required this.shippingFee,
    required this.grandTotal,
    this.deliveryCompanies = const [],
    this.deliveryOptions = const [],
    this.selectedDeliveryType,
    required this.shippingOptions,
    this.selectedShippingOption,
    this.paymentPolicy,
    this.isInterGovernorate = false,
    this.originGovernorates = const [],
    this.deliveryNotice,
    this.allowsCod = true,
    this.codDisabledMessage,
    this.message,
  });

  final String currency;
  final String currencySymbol;
  final bool isServiceable;
  final String deliveryCoverageType;
  final int? addressId;
  final List<CartQuoteItemModel> items;
  final double? grossSubtotal;
  final double subtotal;
  final double productDiscountTotal;
  final double netSubtotal;
  final String? couponCode;
  final double couponDiscountTotal;
  final double shippingFee;
  final double grandTotal;
  final List<CartDeliveryCompanyModel> deliveryCompanies;
  final List<CartDeliveryOptionModel> deliveryOptions;
  final CartDeliveryOptionModel? selectedDeliveryType;
  final List<CartShippingOptionModel> shippingOptions;
  final CartShippingOptionModel? selectedShippingOption;
  final CartPaymentPolicyModel? paymentPolicy;
  final bool isInterGovernorate;
  final List<OriginGovernorate> originGovernorates;
  final String? deliveryNotice;
  final bool allowsCod;
  final String? codDisabledMessage;
  final String? message;

  bool get isCustomCoordination =>
      deliveryCoverageType == 'custom_coordination';

  double get effectiveGrossSubtotal => grossSubtotal ?? subtotal;

  CartDeliveryOptionModel? get activeDeliveryOption => selectedDeliveryType;

  /// الشركات المؤهلة لتغطية العنوان، مع تجميع احتياطي من deliveryOptions عند غياب الحقل من خادم قديم
  List<CartDeliveryCompanyModel> get effectiveDeliveryCompanies {
    if (deliveryCompanies.isNotEmpty) return deliveryCompanies;
    if (deliveryOptions.isEmpty) return const [];

    final grouped = <int, List<CartDeliveryOptionModel>>{};
    for (final option in deliveryOptions) {
      grouped.putIfAbsent(option.logisticId, () => []).add(option);
    }

    return grouped.entries.map((entry) {
      final types = entry.value;
      final first = types.first;
      return CartDeliveryCompanyModel(
        logisticId: first.logisticId,
        logisticName: first.logisticName.trim().isEmpty
            ? first.displayName
            : first.logisticName,
        featureImage: first.logisticImage ?? '',
        typesCount: types.length,
        hasMultipleTypes: types.length > 1,
        defaultDeliveryTypeId: first.deliveryTypeId,
        shippingFeeFinal: first.shippingFeeFinal,
        formattedFee: first.shippingFeeFinal <= 0
            ? 'مجاناً'
            : '${first.shippingFeeFinal} ${first.currencySymbol}',
        durationText: first.formattedDuration,
        durationMinutes: first.minDuration > 0 ? first.minDuration : 0,
        deliveryTypes: types,
      );
    }).toList();
  }

  factory CartQuoteModel.fromJson(Map<String, dynamic> json) {
    final subtotal = _toDouble(json['subtotal']);
    final gross = json['gross_subtotal'] != null
        ? _toDouble(json['gross_subtotal'])
        : subtotal;
    final isServiceable = json['is_serviceable'] == true;
    final coverageType =
        (json['delivery_coverage_type'] ??
                (isServiceable ? 'standard' : 'custom_coordination'))
            .toString();

    final paymentPolicy = json['payment_policy'] is Map<String, dynamic>
        ? CartPaymentPolicyModel.fromJson(
            json['payment_policy'] as Map<String, dynamic>,
          )
        : null;
    final rawAllowsCod = json['allows_cod'];
    final allowsCod = rawAllowsCod is bool
        ? rawAllowsCod
        : (paymentPolicy?.cashOnDeliveryAllowed ?? true);
    final originGovernorates =
        (json['origin_governorates'] as List<dynamic>?)
            ?.whereType<Map<String, dynamic>>()
            .map(OriginGovernorate.fromJson)
            .toList() ??
        const <OriginGovernorate>[];

    return CartQuoteModel(
      currency: (json['currency'] ?? 'YER').toString(),
      currencySymbol: (json['currency_symbol'] ?? 'ر.ي').toString(),
      isServiceable: isServiceable,
      deliveryCoverageType: coverageType,
      addressId: json['address_id'] != null
          ? int.tryParse(json['address_id'].toString())
          : null,
      items:
          (json['items'] as List<dynamic>?)
              ?.map(
                (item) =>
                    CartQuoteItemModel.fromJson(item as Map<String, dynamic>),
              )
              .toList() ??
          const [],
      grossSubtotal: gross,
      subtotal: subtotal,
      productDiscountTotal: _toDouble(json['product_discount_total']),
      netSubtotal: _toDouble(json['net_subtotal']),
      couponCode: json['coupon_code']?.toString(),
      couponDiscountTotal: _toDouble(json['coupon_discount_total']),
      shippingFee: _toDouble(json['shipping_fee']),
      grandTotal: _toDouble(json['grand_total']),
      deliveryCompanies:
          (json['delivery_companies'] as List<dynamic>?)
              ?.whereType<Map<String, dynamic>>()
              .map(CartDeliveryCompanyModel.fromJson)
              .toList() ??
          const [],
      deliveryOptions:
          (json['delivery_options'] as List<dynamic>?)
              ?.whereType<Map<String, dynamic>>()
              .map(CartDeliveryOptionModel.fromJson)
              .toList() ??
          const [],
      selectedDeliveryType:
          json['selected_delivery_type'] is Map<String, dynamic>
          ? CartDeliveryOptionModel.fromJson(
              json['selected_delivery_type'] as Map<String, dynamic>,
            )
          : null,
      shippingOptions:
          (json['shipping_options'] as List<dynamic>?)
              ?.map(
                (opt) => CartShippingOptionModel.fromJson(
                  opt as Map<String, dynamic>,
                ),
              )
              .toList() ??
          const [],
      selectedShippingOption: json['selected_shipping_option'] != null
          ? CartShippingOptionModel.fromJson(
              json['selected_shipping_option'] as Map<String, dynamic>,
            )
          : null,
      paymentPolicy: paymentPolicy,
      isInterGovernorate: json['is_inter_governorate'] == true,
      originGovernorates: originGovernorates,
      deliveryNotice: json['delivery_notice']?.toString(),
      allowsCod: allowsCod,
      codDisabledMessage: paymentPolicy?.message,
      message: json['message']?.toString(),
    );
  }

  static double _toDouble(dynamic val) {
    if (val == null) return 0.0;
    if (val is num) return val.toDouble();
    return double.tryParse(val.toString()) ?? 0.0;
  }
}

/// تفاصيل سطر المنتج المحسوب من السيرفر
class CartQuoteItemModel {
  const CartQuoteItemModel({
    required this.productId,
    required this.productVariationId,
    required this.name,
    required this.sku,
    required this.qty,
    required this.unitPrice,
    required this.unitDiscount,
    required this.effectiveUnitPrice,
    required this.lineSubtotal,
    required this.lineProductDiscount,
    required this.lineTotal,
  });

  final int productId;
  final int productVariationId;
  final String name;
  final String sku;
  final int qty;
  final double unitPrice;
  final double unitDiscount;
  final double effectiveUnitPrice;
  final double lineSubtotal;
  final double lineProductDiscount;
  final double lineTotal;

  factory CartQuoteItemModel.fromJson(Map<String, dynamic> json) {
    return CartQuoteItemModel(
      productId: int.tryParse(json['product_id']?.toString() ?? '0') ?? 0,
      productVariationId:
          int.tryParse(json['product_variation_id']?.toString() ?? '0') ?? 0,
      name: (json['name'] ?? '').toString(),
      sku: (json['sku'] ?? '').toString(),
      qty: int.tryParse(json['qty']?.toString() ?? '1') ?? 1,
      unitPrice: CartQuoteModel._toDouble(json['unit_price']),
      unitDiscount: CartQuoteModel._toDouble(json['unit_discount']),
      effectiveUnitPrice: CartQuoteModel._toDouble(
        json['effective_unit_price'],
      ),
      lineSubtotal: CartQuoteModel._toDouble(json['line_subtotal']),
      lineProductDiscount: CartQuoteModel._toDouble(
        json['line_product_discount'],
      ),
      lineTotal: CartQuoteModel._toDouble(json['line_total']),
    );
  }
}

/// خيار الشحن والتوصيل الجغرافي المسترجع من السيرفر
class CartShippingOptionModel {
  const CartShippingOptionModel({
    required this.id,
    required this.name,
    required this.zoneName,
    required this.fee,
    required this.formattedFee,
    required this.durationMinutes,
    required this.durationText,
  });

  final String id;
  final String name;
  final String zoneName;
  final double fee;
  final String formattedFee;
  final int durationMinutes;
  final String durationText;

  factory CartShippingOptionModel.fromJson(Map<String, dynamic> json) {
    return CartShippingOptionModel(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      zoneName: (json['zone_name'] ?? '').toString(),
      fee: CartQuoteModel._toDouble(json['fee']),
      formattedFee: (json['formatted_fee'] ?? '').toString(),
      durationMinutes:
          int.tryParse(json['duration_minutes']?.toString() ?? '0') ?? 0,
      durationText: (json['duration_text'] ?? '').toString(),
    );
  }
}

/// خيار التوصيل الديناميكي المفصل المسترجع ضمن delivery_options في عرض السعر
class CartDeliveryOptionModel {
  const CartDeliveryOptionModel({
    required this.deliveryTypeId,
    required this.logisticId,
    required this.logisticName,
    this.logisticImage,
    required this.code,
    required this.displayName,
    required this.pricingType,
    this.distanceKm,
    required this.minDuration,
    required this.maxDuration,
    required this.durationUnit,
    this.isOfferEligible = false,
    this.offerMinGrossSubtotal,
    this.offerDiscountType,
    this.offerDiscountValue,
    this.offerApplied = false,
    this.offerMessage,
    required this.shippingFeeOriginal,
    required this.shippingDiscountAmount,
    required this.shippingFeeFinal,
    required this.currencyCode,
    required this.currencySymbol,
  });

  final int deliveryTypeId;
  final int logisticId;
  final String logisticName;
  final String? logisticImage;
  final String code;
  final String displayName;
  final String pricingType;
  final double? distanceKm;
  final int minDuration;
  final int maxDuration;
  final String durationUnit;
  final bool isOfferEligible;
  final double? offerMinGrossSubtotal;
  final String? offerDiscountType;
  final double? offerDiscountValue;
  final bool offerApplied;
  final String? offerMessage;
  final double shippingFeeOriginal;
  final double shippingDiscountAmount;
  final double shippingFeeFinal;
  final String currencyCode;
  final String currencySymbol;

  String get formattedDuration {
    final unit = durationUnit == 'days' ? 'يوم' : 'ساعة';
    if (minDuration <= 0 && maxDuration <= 0) {
      return '';
    }
    if (minDuration == maxDuration || maxDuration <= 0) {
      return 'خلال $minDuration $unit';
    }
    return 'خلال $minDuration إلى $maxDuration $unit';
  }

  factory CartDeliveryOptionModel.fromJson(Map<String, dynamic> json) {
    final localizedName = json['name'];
    final fallbackName = localizedName is Map
        ? (localizedName['ar'] ?? localizedName['en'] ?? json['code'] ?? '')
              .toString()
        : (json['code'] ?? '').toString();

    return CartDeliveryOptionModel(
      deliveryTypeId:
          int.tryParse(json['delivery_type_id']?.toString() ?? '0') ?? 0,
      logisticId: int.tryParse(json['logistic_id']?.toString() ?? '0') ?? 0,
      logisticName: (json['logistic_name'] ?? '').toString(),
      logisticImage: json['logistic_image']?.toString(),
      code: (json['code'] ?? '').toString(),
      displayName: (json['display_name'] ?? fallbackName).toString(),
      pricingType: (json['pricing_type'] ?? 'fixed').toString(),
      distanceKm: json['distance_km'] != null
          ? CartQuoteModel._toDouble(json['distance_km'])
          : null,
      minDuration: int.tryParse(json['min_duration']?.toString() ?? '0') ?? 0,
      maxDuration: int.tryParse(json['max_duration']?.toString() ?? '0') ?? 0,
      durationUnit: (json['duration_unit'] ?? 'days').toString(),
      isOfferEligible: json['is_offer_eligible'] == true,
      offerMinGrossSubtotal: json['offer_min_gross_subtotal'] != null
          ? CartQuoteModel._toDouble(json['offer_min_gross_subtotal'])
          : null,
      offerDiscountType: json['offer_discount_type']?.toString(),
      offerDiscountValue: json['offer_discount_value'] != null
          ? CartQuoteModel._toDouble(json['offer_discount_value'])
          : null,
      offerApplied: json['offer_applied'] == true,
      offerMessage: json['offer_message']?.toString(),
      shippingFeeOriginal: CartQuoteModel._toDouble(
        json['shipping_fee_original'],
      ),
      shippingDiscountAmount: CartQuoteModel._toDouble(
        json['shipping_discount_amount'],
      ),
      shippingFeeFinal: CartQuoteModel._toDouble(json['shipping_fee_final']),
      currencyCode: (json['currency_code'] ?? 'YER').toString(),
      currencySymbol: (json['currency_symbol'] ?? 'ر.ي').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
    'delivery_type_id': deliveryTypeId,
    'logistic_id': logisticId,
    'logistic_name': logisticName,
    'logistic_image': logisticImage,
    'code': code,
    'display_name': displayName,
    'pricing_type': pricingType,
    'distance_km': distanceKm,
    'min_duration': minDuration,
    'max_duration': maxDuration,
    'duration_unit': durationUnit,
    'is_offer_eligible': isOfferEligible,
    'offer_min_gross_subtotal': offerMinGrossSubtotal,
    'offer_discount_type': offerDiscountType,
    'offer_discount_value': offerDiscountValue,
    'offer_applied': offerApplied,
    'offer_message': offerMessage,
    'shipping_fee_original': shippingFeeOriginal,
    'shipping_discount_amount': shippingDiscountAmount,
    'shipping_fee_final': shippingFeeFinal,
    'currency_code': currencyCode,
    'currency_symbol': currencySymbol,
  };
}

/// شركة توصيل مجمّعة من السيرفر ضمن delivery_companies لتسهيل العرض حسب المنطقة
class CartDeliveryCompanyModel {
  const CartDeliveryCompanyModel({
    required this.logisticId,
    required this.logisticName,
    required this.featureImage,
    required this.typesCount,
    required this.hasMultipleTypes,
    required this.defaultDeliveryTypeId,
    required this.shippingFeeFinal,
    required this.formattedFee,
    required this.durationText,
    required this.durationMinutes,
    required this.deliveryTypes,
  });

  final int logisticId;
  final String logisticName;
  final String featureImage;
  final int typesCount;
  final bool hasMultipleTypes;
  final int defaultDeliveryTypeId;
  final double shippingFeeFinal;
  final String formattedFee;
  final String durationText;
  final int durationMinutes;
  final List<CartDeliveryOptionModel> deliveryTypes;

  CartDeliveryOptionModel? get defaultOption {
    for (final option in deliveryTypes) {
      if (option.deliveryTypeId == defaultDeliveryTypeId) return option;
    }
    return deliveryTypes.isNotEmpty ? deliveryTypes.first : null;
  }

  factory CartDeliveryCompanyModel.fromJson(Map<String, dynamic> json) {
    final rawTypes = (json['delivery_types'] as List<dynamic>?)
            ?.whereType<Map<String, dynamic>>()
            .map(CartDeliveryOptionModel.fromJson)
            .toList() ??
        const <CartDeliveryOptionModel>[];
    final count = int.tryParse(json['types_count']?.toString() ?? '') ??
        rawTypes.length;
    final defaultId =
        int.tryParse(json['default_delivery_type_id']?.toString() ?? '') ??
            (rawTypes.isNotEmpty ? rawTypes.first.deliveryTypeId : 0);

    return CartDeliveryCompanyModel(
      logisticId: int.tryParse(json['logistic_id']?.toString() ?? '0') ?? 0,
      logisticName: (json['logistic_name'] ?? '').toString(),
      featureImage: (json['feature_image'] ?? '').toString(),
      typesCount: count,
      hasMultipleTypes: json['has_multiple_types'] == true || count > 1,
      defaultDeliveryTypeId: defaultId,
      shippingFeeFinal: CartQuoteModel._toDouble(json['shipping_fee_final']),
      formattedFee: (json['formatted_fee'] ?? '').toString(),
      durationText: (json['duration_text'] ?? '').toString(),
      durationMinutes:
          int.tryParse(json['duration_minutes']?.toString() ?? '0') ?? 0,
      deliveryTypes: rawTypes,
    );
  }
}

/// محافظة المنشأ التي تتوفر فيها منتجات السلة
class OriginGovernorate {
  const OriginGovernorate({required this.id, required this.name});

  final int id;
  final String name;

  factory OriginGovernorate.fromJson(Map<String, dynamic> json) {
    return OriginGovernorate(
      id: int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      name: (json['name'] ?? '').toString(),
    );
  }
}

/// سياسة الدفع عند الاستلام المقررة من السيرفر للعميل الحالي
class CartPaymentPolicyModel {
  const CartPaymentPolicyModel({
    required this.cashOnDeliveryAllowed,
    this.reasonCode,
    this.message,
  });

  final bool cashOnDeliveryAllowed;
  final String? reasonCode;
  final String? message;

  factory CartPaymentPolicyModel.fromJson(Map<String, dynamic> json) {
    return CartPaymentPolicyModel(
      cashOnDeliveryAllowed: json['cash_on_delivery_allowed'] != false,
      reasonCode: json['reason_code']?.toString(),
      message: json['message']?.toString(),
    );
  }
}

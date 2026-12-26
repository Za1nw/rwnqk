class OrderItemAttribute {
  final String name;
  final String value;

  const OrderItemAttribute({required this.name, required this.value});

  String get displayLabel =>
      name.trim().isEmpty ? value.trim() : '${name.trim()}: ${value.trim()}';
}

class OrderDetailsItem {
  final String? productId;
  final String title;
  final String subtitle;
  final int quantity;
  final double unitPrice;
  final double? totalPrice;
  final String? imageUrl;
  final List<OrderItemAttribute> attributes;
  final double? originalUnitPrice;
  final double? originalTotalPrice;
  final double? discountAmount;

  const OrderDetailsItem({
    this.productId,
    required this.title,
    required this.subtitle,
    required this.quantity,
    required this.unitPrice,
    this.totalPrice,
    this.imageUrl,
    this.attributes = const [],
    this.originalUnitPrice,
    this.originalTotalPrice,
    this.discountAmount,
  });

  factory OrderDetailsItem.fromJson(Map<String, dynamic> json) {
    final rawQty = json['quantity'] ?? json['qty'] ?? 1;
    final qty = rawQty is num
        ? rawQty.toInt()
        : int.tryParse(rawQty.toString()) ?? 1;
    final rawPrice = json['unit_price'] ?? json['price'] ?? 0.0;
    final price = rawPrice is num
        ? rawPrice.toDouble()
        : double.tryParse(rawPrice.toString()) ?? 0.0;
    final rawTotal = json['total_price'] ?? json['totalPrice'];
    final totalPrice = rawTotal is num
        ? rawTotal.toDouble()
        : double.tryParse(rawTotal?.toString() ?? '');

    double? parseNullableDouble(dynamic val) {
      if (val == null || val.toString().trim().isEmpty) return null;
      if (val is num) return val.toDouble();
      return double.tryParse(val.toString().trim());
    }

    final rawProductId = (json['product_id'] ?? json['productId'])
        ?.toString()
        .trim();
    final parsedProductId =
        (rawProductId != null && rawProductId.isNotEmpty && rawProductId != '0')
        ? rawProductId
        : null;

    final rawImage =
        (json['image'] ??
                json['image_url'] ??
                json['imageUrl'] ??
                json['thumbnail'] ??
                json['thumbnail_url'] ??
                json['product_image'])
            ?.toString()
            .trim();
    final imageUrl = (rawImage != null && rawImage.isNotEmpty)
        ? rawImage
        : null;

    final parsedAttributes = _parseAttributes(json);

    final originalUnitPrice = parseNullableDouble(
      json['original_unit_price'] ??
          json['originalUnitPrice'] ??
          json['unit_price_before_discount'] ??
          json['compare_at_price'] ??
          json['base_price'] ??
          json['price_before_discount'],
    );
    final originalTotalPrice = parseNullableDouble(
      json['original_total_price'] ??
          json['originalTotalPrice'] ??
          json['total_price_before_discount'],
    );
    final discountAmount = parseNullableDouble(
      json['discount_amount'] ?? json['discountAmount'] ?? json['discount'],
    );

    return OrderDetailsItem(
      productId: parsedProductId,
      title: (json['title'] ?? json['product_name'] ?? '').toString(),
      subtitle: (json['subtitle'] ?? json['sku'] ?? '').toString(),
      quantity: qty,
      unitPrice: price,
      totalPrice: totalPrice,
      imageUrl: imageUrl,
      attributes: parsedAttributes,
      originalUnitPrice: originalUnitPrice,
      originalTotalPrice: originalTotalPrice,
      discountAmount: discountAmount,
    );
  }

  static List<OrderItemAttribute> _parseAttributes(Map<String, dynamic> json) {
    final raw =
        json['attributes'] ??
        json['variation_attributes'] ??
        json['variationAttributes'] ??
        json['options'] ??
        json['variants'];
    final result = <OrderItemAttribute>[];

    if (raw is List) {
      for (final entry in raw) {
        if (entry is Map) {
          final name =
              (entry['name'] ??
                      entry['attribute_name'] ??
                      entry['attribute'] ??
                      entry['key'] ??
                      entry['label'] ??
                      '')
                  .toString()
                  .trim();
          final value =
              (entry['value'] ??
                      entry['option'] ??
                      entry['attribute_value'] ??
                      entry['val'] ??
                      '')
                  .toString()
                  .trim();
          if (value.isNotEmpty) {
            result.add(OrderItemAttribute(name: name, value: value));
          }
        } else if (entry != null && entry.toString().trim().isNotEmpty) {
          result.add(
            OrderItemAttribute(name: '', value: entry.toString().trim()),
          );
        }
      }
    } else if (raw is Map) {
      for (final entry in raw.entries) {
        final name = entry.key.toString().trim();
        final value = (entry.value ?? '').toString().trim();
        if (value.isNotEmpty) {
          result.add(OrderItemAttribute(name: name, value: value));
        }
      }
    } else {
      final fallback = (json['variant_text'] ?? json['variation_name'])
          ?.toString()
          .trim();
      if (fallback != null && fallback.isNotEmpty) {
        result.add(OrderItemAttribute(name: '', value: fallback));
      }
    }

    return result;
  }

  double get lineTotal => totalPrice ?? quantity * unitPrice;

  double? get effectiveOriginalUnitPrice {
    if (originalUnitPrice != null && originalUnitPrice! > unitPrice + 0.001) {
      return originalUnitPrice;
    }
    if (originalTotalPrice != null &&
        quantity > 0 &&
        originalTotalPrice! > lineTotal + 0.001) {
      return originalTotalPrice! / quantity;
    }
    if (discountAmount != null && discountAmount! > 0.001 && quantity > 0) {
      return (lineTotal + discountAmount!) / quantity;
    }
    return null;
  }

  double? get effectiveOriginalLineTotal {
    if (originalTotalPrice != null && originalTotalPrice! > lineTotal + 0.001) {
      return originalTotalPrice;
    }
    final origUnit = effectiveOriginalUnitPrice;
    if (origUnit != null && origUnit > unitPrice + 0.001) {
      return origUnit * quantity;
    }
    if (discountAmount != null && discountAmount! > 0.001) {
      return lineTotal + discountAmount!;
    }
    return null;
  }

  bool get hasDiscount => effectiveOriginalLineTotal != null;
}

class OrderTimelineEntry {
  final int? id;
  final String statusTo;
  final String? note;
  final DateTime? createdAt;

  const OrderTimelineEntry({
    this.id,
    required this.statusTo,
    this.note,
    this.createdAt,
  });

  factory OrderTimelineEntry.fromJson(Map<String, dynamic> json) {
    final rawCreatedAt = json['created_at']?.toString();
    return OrderTimelineEntry(
      id: int.tryParse(json['id']?.toString() ?? ''),
      statusTo: (json['status_to'] ?? '').toString(),
      note: json['note']?.toString(),
      createdAt: rawCreatedAt != null && rawCreatedAt.isNotEmpty
          ? DateTime.tryParse(rawCreatedAt)
          : null,
    );
  }
}

class OrderDetailsModel {
  final List<OrderDetailsItem> items;
  final double subtotal;
  final double shippingFee;
  final double discountAmount;
  final double productDiscountAmount;
  final double? totalAmount;
  final String shippingMethodKey;
  final String paymentMethodKey;
  final String deliveryName;
  final String deliveryPhone;
  final String addressLine;

  // حقول التتبع والدفع والتنسيق الخاص والإيصالات المعتمدة من Laravel
  final int? orderId;
  final int? orderGroupId;
  final String? orderCode;
  final String? deliveryStatus;
  final String? paymentStatus;
  final String? logisticName;
  final List<OrderTimelineEntry> timeline;
  final String? deliveryCoordinationStatus;
  final double? proposedCustomShippingFee;
  final double? agreedCustomShippingFee;
  final DateTime? priceAcceptanceExpiresAt;
  final DateTime? coordinationExpiresAt;
  final String? receiptStatus;
  final String? receiptRejectionReason;
  final int receiptSubmissionAttempts;
  final int maxReceiptUploadAttempts;
  final DateTime? receiptUploadExpiresAt;
  final String? externalCarrierName;
  final String? externalCarrierPhone;
  final String? externalCarrierTracking;
  final DateTime? handedToExternalCarrierAt;
  final String? coordinationNotes;

  const OrderDetailsModel({
    required this.items,
    required this.subtotal,
    required this.shippingFee,
    this.discountAmount = 0.0,
    this.productDiscountAmount = 0.0,
    this.totalAmount,
    required this.shippingMethodKey,
    required this.paymentMethodKey,
    required this.deliveryName,
    required this.deliveryPhone,
    required this.addressLine,
    this.orderId,
    this.orderGroupId,
    this.orderCode,
    this.deliveryStatus,
    this.paymentStatus,
    this.logisticName,
    this.timeline = const [],
    this.deliveryCoordinationStatus,
    this.proposedCustomShippingFee,
    this.agreedCustomShippingFee,
    this.priceAcceptanceExpiresAt,
    this.coordinationExpiresAt,
    this.receiptStatus,
    this.receiptRejectionReason,
    this.receiptSubmissionAttempts = 0,
    this.maxReceiptUploadAttempts = 3,
    this.receiptUploadExpiresAt,
    this.externalCarrierName,
    this.externalCarrierPhone,
    this.externalCarrierTracking,
    this.handedToExternalCarrierAt,
    this.coordinationNotes,
  });

  double get effectiveTotal =>
      totalAmount ??
      (subtotal - discountAmount - productDiscountAmount + shippingFee).clamp(
        0.0,
        double.infinity,
      );

  bool get isFeeProposed =>
      (deliveryCoordinationStatus == 'price_proposed' ||
          deliveryCoordinationStatus == 'fee_proposed') &&
      proposedCustomShippingFee != null;

  bool get isReceiptRejected => receiptStatus == 'rejected';

  bool get isAwaitingReceiptUpload => receiptStatus == 'awaiting_upload';

  int get remainingReceiptAttempts {
    final rem = maxReceiptUploadAttempts - receiptSubmissionAttempts;
    return rem > 0 ? rem : 0;
  }

  bool get hasExternalCarrierInfo =>
      (externalCarrierName?.trim().isNotEmpty ?? false) ||
      (externalCarrierPhone?.trim().isNotEmpty ?? false);

  bool get isHandedToExternalCarrier =>
      handedToExternalCarrierAt != null || hasExternalCarrierInfo;

  bool get canUploadOrReuploadReceipt =>
      (isReceiptRejected || isAwaitingReceiptUpload) &&
      remainingReceiptAttempts > 0;

  factory OrderDetailsModel.fromJson(Map<String, dynamic> json) {
    final detailsMap = json['details'] is Map<String, dynamic>
        ? json['details'] as Map<String, dynamic>
        : json;

    final rawItems = detailsMap['items'] ?? json['items'] ?? const [];
    final itemsList = (rawItems is List ? rawItems : const [])
        .whereType<Map>()
        .map((e) => OrderDetailsItem.fromJson(Map<String, dynamic>.from(e)))
        .toList();

    final rawTimeline = json['timeline'];
    final timelineList = (rawTimeline is List ? rawTimeline : const [])
        .whereType<Map>()
        .map((e) => OrderTimelineEntry.fromJson(Map<String, dynamic>.from(e)))
        .toList();

    double parseDouble(dynamic val, [double fallback = 0.0]) {
      if (val is num) return val.toDouble();
      return double.tryParse(val?.toString() ?? '') ?? fallback;
    }

    double? parseNullableDouble(dynamic val) {
      if (val == null || val.toString().trim().isEmpty) return null;
      if (val is num) return val.toDouble();
      return double.tryParse(val.toString().trim());
    }

    DateTime? parseDate(dynamic val) {
      if (val == null || val.toString().trim().isEmpty) return null;
      return DateTime.tryParse(val.toString().trim());
    }

    final subtotal = parseDouble(detailsMap['subtotal'] ?? json['subtotal']);
    final shippingFee = parseDouble(
      detailsMap['shippingFee'] ??
          detailsMap['shipping_fee'] ??
          json['shipping_fee'],
    );
    final discountAmount = parseDouble(
      detailsMap['discountAmount'] ??
          detailsMap['discount_amount'] ??
          json['discount_amount'],
    );
    final productDiscountAmount = parseDouble(
      detailsMap['productDiscountAmount'] ?? json['product_discount_amount'],
    );
    final totalAmount = parseNullableDouble(
      json['total'] ?? json['total_amount'],
    );

    return OrderDetailsModel(
      items: itemsList,
      subtotal: subtotal,
      shippingFee: shippingFee,
      discountAmount: discountAmount,
      productDiscountAmount: productDiscountAmount,
      totalAmount: totalAmount,
      shippingMethodKey:
          (detailsMap['shippingMethodKey'] ??
                  detailsMap['shipping_method'] ??
                  json['logistic_name'] ??
                  '')
              .toString(),
      paymentMethodKey:
          (detailsMap['paymentMethodKey'] ??
                  detailsMap['payment_method'] ??
                  json['payment_method'] ??
                  '')
              .toString(),
      deliveryName:
          (detailsMap['deliveryName'] ??
                  detailsMap['delivery_name'] ??
                  json['delivery_name'] ??
                  '')
              .toString(),
      deliveryPhone:
          (detailsMap['deliveryPhone'] ??
                  detailsMap['delivery_phone'] ??
                  json['delivery_phone'] ??
                  '')
              .toString(),
      addressLine:
          (detailsMap['addressLine'] ??
                  detailsMap['address_line'] ??
                  json['address_line'] ??
                  '')
              .toString(),
      orderId: int.tryParse(json['order_id']?.toString() ?? ''),
      orderGroupId: int.tryParse(json['order_group_id']?.toString() ?? ''),
      orderCode: json['order_code']?.toString(),
      deliveryStatus: (json['delivery_status'] ?? json['status'])?.toString(),
      paymentStatus: json['payment_status']?.toString(),
      logisticName: json['logistic_name']?.toString(),
      timeline: timelineList,
      deliveryCoordinationStatus: json['delivery_coordination_status']
          ?.toString(),
      proposedCustomShippingFee: parseNullableDouble(
        json['proposed_custom_shipping_fee'],
      ),
      agreedCustomShippingFee: parseNullableDouble(
        json['agreed_custom_shipping_fee'],
      ),
      priceAcceptanceExpiresAt: parseDate(json['price_acceptance_expires_at']),
      coordinationExpiresAt: parseDate(json['coordination_expires_at']),
      receiptStatus: json['receipt_status']?.toString(),
      receiptRejectionReason: json['receipt_rejection_reason']?.toString(),
      receiptSubmissionAttempts:
          int.tryParse(
            json['receipt_submission_attempts']?.toString() ?? '0',
          ) ??
          0,
      maxReceiptUploadAttempts:
          int.tryParse(
            json['max_receipt_upload_attempts']?.toString() ?? '3',
          ) ??
          3,
      receiptUploadExpiresAt: parseDate(json['receipt_upload_expires_at']),
      externalCarrierName: json['external_carrier_name']?.toString(),
      externalCarrierPhone: json['external_carrier_phone']?.toString(),
      externalCarrierTracking: json['external_carrier_tracking']?.toString(),
      handedToExternalCarrierAt: parseDate(
        json['handed_to_external_carrier_at'],
      ),
      coordinationNotes: json['coordination_notes']?.toString(),
    );
  }

  double get total => effectiveTotal;

  String get paymentMethod => paymentMethodKey;
  String get shippingMethod => shippingMethodKey;
}

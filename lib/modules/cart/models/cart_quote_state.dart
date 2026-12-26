import 'package:flutter/foundation.dart';
import 'package:rwnaqk_frontend/modules/cart/data/models/cart_quote_model.dart';

/// حالات آلة حالة عرض السعر الخادمي
enum CartQuoteStatus {
  /// السلة فارغة أو لم يتم طلب عرض سعر بعد
  idle,

  /// جاري احتساب عرض السعر من خادم Laravel
  loading,

  /// تم احتساب عرض السعر بنجاح وتوثيقه من الخادم
  valid,

  /// طرأ تغيير على السلة (كمية أو عنصر أو كوبون أو عنوان) مما أبطل صلاحية عرض السعر الحالي
  stale,

  /// فشل احتساب عرض السعر من الخادم (خطأ شبكة، عدم تغطية، أو خطأ تحقق)
  failed,
}

/// حالة تسعير وعرض أسعار السلة الخادمية المعتمدة (Authoritative Server Pricing State)
@immutable
class CartQuoteState {
  const CartQuoteState({
    this.status = CartQuoteStatus.idle,
    this.quote,
    this.requestFingerprint,
    this.requestItemsKey,
    this.generation = 0,
    this.errorMessage,
    this.couponCode,
    this.addressId,
    this.shippingOptionId,
    this.deliveryTypeCode,
    this.deliveryTypeId,
    this.cachedDeliveryOptions = const [],
  });

  /// الحالة التشغيلية الحالية لعرض السعر
  final CartQuoteStatus status;

  /// كائن عرض السعر الموثق الصادر من Laravel
  final CartQuoteModel? quote;

  /// البصمة الفريدة للطلب لمنع استجابات السباق الزمني
  final String? requestFingerprint;

  /// توقيع عناصر السلة التي حُسب لها هذا العرض
  final String? requestItemsKey;

  /// رقم الجيل التصاعدي للطلب
  final int generation;

  /// رسالة الخطأ في حال الفشل
  final String? errorMessage;

  /// كود الكوبون المطبق
  final String? couponCode;

  /// معرف عنوان الشحن المعتمد في الحساب
  final int? addressId;

  /// معرف خيار الشحن المختار
  final String? shippingOptionId;

  /// كود نوع التوصيل المختار
  final String? deliveryTypeCode;

  /// معرف نوع التوصيل المختار
  final int? deliveryTypeId;

  /// خيارات التوصيل المخزنة مؤقتاً للعرض الفوري قبل استجابة السيرفر
  final List<CartDeliveryOptionModel> cachedDeliveryOptions;

  /// هل عرض السعر صالح وموثق من الخادم؟
  bool get isValid => status == CartQuoteStatus.valid && quote != null;

  /// هل جاري تحميل عرض السعر؟
  bool get isLoading => status == CartQuoteStatus.loading;

  /// هل أصبح عرض السعر غير صالح نتيجة تعديل السلة؟
  bool get isStale => status == CartQuoteStatus.stale;

  /// هل فشل جلب عرض السعر؟
  bool get isFailed => status == CartQuoteStatus.failed;

  /// هل العنوان مغطى بخدمة التوصيل؟
  bool get isServiceable => quote?.isServiceable ?? true;

  /// هل التوصيل يتطلب تنسيقاً خاصاً؟
  bool get isCustomCoordination => quote?.isCustomCoordination ?? false;

  /// إجمالي السلة قبل خصومات المنتجات من السيرفر (لعداد الشحن المجاني)
  double get grossSubtotal => quote?.effectiveGrossSubtotal ?? 0.0;

  /// إجمالي المنتجات الصادر من السيرفر
  double get subtotal => quote?.subtotal ?? 0.0;

  /// إجمالي الخصومات على المنتجات من السيرفر
  double get productDiscountTotal => quote?.productDiscountTotal ?? 0.0;

  /// صافي إجمالي المنتجات بعد خصم المنتجات (قبل خصم الكوبون والشحن)
  double get netSubtotal {
    if (quote == null) return 0.0;
    if (quote!.netSubtotal > 0 || quote!.productDiscountTotal > 0) {
      return quote!.netSubtotal;
    }
    return (subtotal - productDiscountTotal).clamp(0.0, double.infinity);
  }

  /// الخصم المطبق عبر الكوبون من السيرفر
  double get couponDiscountTotal => quote?.couponDiscountTotal ?? 0.0;
  double get discountAmount => couponDiscountTotal;

  /// رسوم المعاينة المحلية اعتماداً على خيارات التوصيل التي أعادها الخادم.
  /// القيمة المحفوظة في الطلب يعيد الخادم احتسابها ولا يعتمد على هذه المعاينة.
  double get shippingFee => isCustomCoordination
      ? 0.0
      : (selectedDeliveryType?.shippingFeeFinal ?? quote?.shippingFee ?? 0.0);

  /// إجمالي تقديري للواجهة. الخادم يعيد التسعير مستقلاً عند إنشاء الطلب.
  double get grandTotal => quote == null
      ? 0.0
      : (netSubtotal - couponDiscountTotal + shippingFee).clamp(
          0.0,
          double.infinity,
        );

  List<CartDeliveryCompanyModel> get deliveryCompanies =>
      quote?.effectiveDeliveryCompanies ?? const [];

  List<CartDeliveryOptionModel> get deliveryOptions =>
      quote?.deliveryOptions ?? const [];

  List<CartDeliveryOptionModel> get effectiveDeliveryOptions =>
      deliveryOptions.isNotEmpty ? deliveryOptions : cachedDeliveryOptions;

  /// خيار التوصيل صاحب أقل حد أدنى للاستفادة من عرض التوصيل (يُستخدم في شاشة السلة)
  CartDeliveryOptionModel? get lowestOfferThresholdOption {
    CartDeliveryOptionModel? best;
    for (final option in effectiveDeliveryOptions) {
      final threshold = option.offerMinGrossSubtotal ?? 0;
      if (!option.isOfferEligible || threshold <= 0) continue;
      if (best == null || threshold < (best.offerMinGrossSubtotal ?? 0)) {
        best = option;
      }
    }
    if (best != null) return best;
    final selected = selectedDeliveryType;
    if (selected != null &&
        selected.isOfferEligible &&
        (selected.offerMinGrossSubtotal ?? 0) > 0) {
      return selected;
    }
    return null;
  }

  CartDeliveryOptionModel? get selectedDeliveryType {
    final selectedCode = deliveryTypeCode;
    if (selectedCode != null && selectedCode.isNotEmpty) {
      for (final option in deliveryOptions) {
        if (option.code == selectedCode) return option;
      }
    }
    return quote?.activeDeliveryOption;
  }

  bool get isInterGovernorate => quote?.isInterGovernorate ?? false;

  List<OriginGovernorate> get originGovernorates =>
      quote?.originGovernorates ?? const [];

  String? get deliveryNotice => quote?.deliveryNotice;

  bool get allowsCod => !isCustomCoordination && (quote?.allowsCod ?? true);

  bool get cashOnDeliveryAllowed =>
      allowsCod && (quote?.paymentPolicy?.cashOnDeliveryAllowed ?? true);

  /// هل عرض السعر صالح ويطابق السلة والعنوان الحاليين؟
  bool matchesContext({required int addressId, required String itemsKey}) {
    return isValid &&
        this.addressId == addressId &&
        quote?.addressId == addressId &&
        requestItemsKey == itemsKey;
  }

  String? get codDisabledMessage =>
      quote?.codDisabledMessage ?? quote?.paymentPolicy?.message;

  String? get codDisabledReason => codDisabledMessage;

  /// رسالة التنبيه أو عدم التغطية
  String? get message => quote?.message ?? errorMessage;

  CartQuoteState copyWith({
    CartQuoteStatus? status,
    CartQuoteModel? Function()? quote,
    String? Function()? requestFingerprint,
    String? Function()? requestItemsKey,
    int? generation,
    String? Function()? errorMessage,
    String? Function()? couponCode,
    int? Function()? addressId,
    String? Function()? shippingOptionId,
    String? Function()? deliveryTypeCode,
    int? Function()? deliveryTypeId,
    List<CartDeliveryOptionModel>? Function()? cachedDeliveryOptions,
  }) {
    return CartQuoteState(
      status: status ?? this.status,
      quote: quote != null ? quote() : this.quote,
      requestFingerprint: requestFingerprint != null
          ? requestFingerprint()
          : this.requestFingerprint,
      requestItemsKey: requestItemsKey != null
          ? requestItemsKey()
          : this.requestItemsKey,
      generation: generation ?? this.generation,
      errorMessage: errorMessage != null ? errorMessage() : this.errorMessage,
      couponCode: couponCode != null ? couponCode() : this.couponCode,
      addressId: addressId != null ? addressId() : this.addressId,
      shippingOptionId: shippingOptionId != null
          ? shippingOptionId()
          : this.shippingOptionId,
      deliveryTypeCode: deliveryTypeCode != null
          ? deliveryTypeCode()
          : this.deliveryTypeCode,
      deliveryTypeId: deliveryTypeId != null
          ? deliveryTypeId()
          : this.deliveryTypeId,
      cachedDeliveryOptions: cachedDeliveryOptions != null
          ? cachedDeliveryOptions() ?? const []
          : this.cachedDeliveryOptions,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CartQuoteState &&
          runtimeType == other.runtimeType &&
          status == other.status &&
          quote == other.quote &&
          requestFingerprint == other.requestFingerprint &&
          requestItemsKey == other.requestItemsKey &&
          generation == other.generation &&
          errorMessage == other.errorMessage &&
          couponCode == other.couponCode &&
          addressId == other.addressId &&
          shippingOptionId == other.shippingOptionId &&
          deliveryTypeCode == other.deliveryTypeCode &&
          deliveryTypeId == other.deliveryTypeId &&
          listEquals(cachedDeliveryOptions, other.cachedDeliveryOptions);

  @override
  int get hashCode => Object.hash(
    status,
    quote,
    requestFingerprint,
    requestItemsKey,
    generation,
    errorMessage,
    couponCode,
    addressId,
    shippingOptionId,
    deliveryTypeCode,
    deliveryTypeId,
    Object.hashAll(cachedDeliveryOptions),
  );
}

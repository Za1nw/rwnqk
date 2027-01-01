import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/di/core_providers.dart';
import 'package:rwnaqk_frontend/core/utils/api_error_utils.dart';
import 'package:rwnaqk_frontend/modules/cart/data/models/cart_quote_model.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/discovery_event_batch_queue.dart';
import 'package:rwnaqk_frontend/modules/catalog/providers/discovery_providers.dart';
import 'package:rwnaqk_frontend/modules/cart/data/repositories/cart_repository.dart';
import 'package:rwnaqk_frontend/modules/cart/models/cart_quote_state.dart';
import 'package:rwnaqk_frontend/modules/cart/models/cart_state.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_product_item.dart';
import 'package:shared_preferences/shared_preferences.dart';

export 'package:rwnaqk_frontend/modules/cart/models/cart_quote_state.dart';
export 'package:rwnaqk_frontend/modules/cart/models/cart_state.dart';
export 'package:rwnaqk_frontend/modules/cart/data/repositories/cart_repository.dart';

/// توقيع عناصر السلة لمراقبة التغييرات وإعادة التسعير التلقائي
final _cartItemsSignatureProvider = Provider<String>((ref) {
  final items = ref.watch(cartProvider.select((s) => s.items));
  return CartQuoteNotifier.buildItemsKey(items);
});

/// معرف العنوان المختار أو الافتراضي الفعال للتسعير التلقائي
final _effectiveQuoteAddressIdProvider = Provider<int?>((ref) {
  final address =
      ref.watch(selectedAddressProvider) ?? ref.watch(defaultAddressProvider);
  if (address == null || address.isEmpty) return null;
  final parsed = int.tryParse(address.id.trim());
  return (parsed != null && parsed > 0) ? parsed : null;
});

/// مزود مستودع عمليات السلة والتسعير الخادمي
final cartRepositoryProvider = Provider<ICartRepository>((ref) {
  final api = ref.watch(apiClientProvider);
  return CartRepositoryImpl(apiClient: api);
});

/// متحكم حالة السلة غير القابلة للتعديل المباشر (CartNotifier)
class CartNotifier extends Notifier<CartState> {
  static const String _storagePrefix = 'cart_items_v1_';
  String? _activeUserId;

  @override
  CartState build() {
    final session = ref.read(authSessionProvider);
    if (session.isAuthenticated && !session.isGuest) {
      final uid = session.customer?.id?.toString();
      if (uid != null && uid.isNotEmpty && _activeUserId != uid) {
        _activeUserId = uid;
        Future.microtask(() => _restoreForUser(uid));
      }
    } else {
      _activeUserId = null;
    }
    return const CartState();
  }

  String _storageKey(String userId) => '$_storagePrefix$userId';

  Future<void> _restoreForUser(String userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!ref.mounted || _activeUserId != userId) return;
      final raw = prefs.getString(_storageKey(userId));
      if (raw == null || raw.trim().isEmpty) return;

      final decoded = jsonDecode(raw);
      if (decoded is! List) return;
      final restored = decoded
          .whereType<Map>()
          .map((e) => CartLineItem.fromJson(Map<String, dynamic>.from(e)))
          .where((line) => line.id.isNotEmpty && line.productId.isNotEmpty)
          .toList(growable: true);

      // Clamp persisted lines too: stock or purchase limits may have changed while the app was closed.
      final seenStock = <String, int>{};
      final seenProductQty = <String, int>{};
      for (var i = 0; i < restored.length; i++) {
        final line = restored[i];
        final stock = line.originalProduct.stockForVariation(
          line.productVariationId,
        );
        final purchaseLimit = line.originalProduct.effectiveMaxPurchaseQty;
        final minQty = line.originalProduct.effectiveMinPurchaseQty;

        final stockKey =
            '${line.productId}:${line.productVariationId ?? 'simple'}';
        final usedStock = seenStock[stockKey] ?? 0;
        final usedProduct = seenProductQty[line.productId] ?? 0;

        final remainingStock = stock == null ? null : stock - usedStock;
        final remainingPurchase = purchaseLimit == null
            ? null
            : purchaseLimit - usedProduct;

        int? allowed;
        if (remainingStock == null) {
          allowed = remainingPurchase;
        } else if (remainingPurchase == null) {
          allowed = remainingStock;
        } else {
          allowed = remainingStock < remainingPurchase
              ? remainingStock
              : remainingPurchase;
        }

        if (allowed != null && allowed <= 0) {
          restored[i] = line.copyWith(quantity: 0);
          continue;
        }

        var qty = line.quantity < minQty ? minQty : line.quantity;
        if (allowed != null && qty > allowed) {
          qty = allowed;
        }
        restored[i] = line.copyWith(quantity: qty);
        seenStock[stockKey] = usedStock + qty;
        seenProductQty[line.productId] = usedProduct + qty;
      }
      restored.removeWhere((line) => line.quantity <= 0);

      if (!ref.mounted || _activeUserId != userId) return;
      if (state.items.isEmpty && restored.isNotEmpty) {
        state = state.copyWith(items: restored);
      }
    } catch (e) {
      debugPrint('[CartNotifier] Failed to restore cart: $e');
    }
  }

  Future<void> _persistCurrent() async {
    final uid =
        _activeUserId ?? ref.read(authSessionProvider).customer?.id?.toString();
    if (uid == null || uid.isEmpty || uid == 'guest') return;
    _activeUserId = uid;
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(
        state.items.map((e) => e.toJson()).toList(growable: false),
      );
      await prefs.setString(_storageKey(uid), encoded);
    } catch (e) {
      debugPrint('[CartNotifier] Failed to persist cart: $e');
    }
  }

  /// مزامنة السلة مع جلسة المستخدم واسترجاعها من التخزين المحلي عند إعادة فتح التطبيق
  void syncWithSession({required String? userId}) {
    final normalized =
        (userId == null || userId == 'guest' || userId.trim().isEmpty)
        ? null
        : userId.trim();
    if (normalized == null) {
      _activeUserId = null;
      state = const CartState();
      return;
    }
    if (_activeUserId != normalized) {
      _activeUserId = normalized;
      state = const CartState();
      Future.microtask(() => _restoreForUser(normalized));
    }
  }

  /// حساب الحد الأعلى المسموح به لسطر السلة مع مراعاة المخزون وسقف الشراء الأعلى.
  int? _remainingAllowedQuantity({
    required List<CartLineItem> items,
    required HomeProductItem product,
    required String productId,
    required int? productVariationId,
    String? excludeLineId,
  }) {
    final stockLimit = product.stockForVariation(productVariationId);
    final purchaseLimit = product.effectiveMaxPurchaseQty;

    int? remainingStock;
    if (stockLimit != null) {
      final usedVariationQty = items
          .where(
            (line) =>
                line.productId == productId &&
                line.productVariationId == productVariationId &&
                line.id != excludeLineId,
          )
          .fold<int>(0, (sum, line) => sum + line.quantity);
      remainingStock = stockLimit - usedVariationQty;
    }

    int? remainingPurchaseLimit;
    if (purchaseLimit != null) {
      final usedProductQty = items
          .where(
            (line) => line.productId == productId && line.id != excludeLineId,
          )
          .fold<int>(0, (sum, line) => sum + line.quantity);
      remainingPurchaseLimit = purchaseLimit - usedProductQty;
    }

    if (remainingStock == null) return remainingPurchaseLimit;
    if (remainingPurchaseLimit == null) return remainingStock;
    return remainingStock < remainingPurchaseLimit
        ? remainingStock
        : remainingPurchaseLimit;
  }

  /// إرجاع رسالة واضحة لسبب منع إضافة المزيد من المنتج إلى السلة (حد أعلى أو مخزون).
  String? getAddToCartBlockedReason(
    HomeProductItem item, {
    int? productVariationId,
  }) {
    if (item.isOutOfStock) {
      return 'هذا المنتج غير متوفر حالياً';
    }
    final stockLimit = item.stockForVariation(productVariationId);
    if (stockLimit != null && stockLimit <= 0) {
      return 'هذا المنتج غير متوفر حالياً';
    }
    final minQty = item.effectiveMinPurchaseQty;
    final purchaseLimit = item.effectiveMaxPurchaseQty;
    final existingProductQty = state.items
        .where((line) => line.productId == item.productId)
        .fold<int>(0, (sum, line) => sum + line.quantity);
    final existingVariationQty = state.items
        .where(
          (line) =>
              line.productId == item.productId &&
              line.productVariationId == productVariationId,
        )
        .fold<int>(0, (sum, line) => sum + line.quantity);

    if (purchaseLimit != null && existingProductQty >= purchaseLimit) {
      return 'وصلت إلى الحد الأعلى للشراء ($purchaseLimit)';
    }
    if (stockLimit != null && existingVariationQty >= stockLimit) {
      return 'تم الوصول إلى أقصى كمية متاحة في المخزون ($stockLimit)';
    }
    if (existingProductQty == 0 &&
        stockLimit != null &&
        stockLimit < minQty) {
      return 'المخزون المتاح أقل من الحد الأدنى للشراء ($minQty)';
    }
    return null;
  }

  /// إضافة منتج إلى السلة مع تثبيت هوية المتغيرات واحترام حدود الشراء والمخزون
  bool addToCart(
    HomeProductItem item, {
    int quantity = 1,
    String? variantText,
    String? stableVariantId,
    int? productVariationId,
    double? rating,
    int? reviewsCount,
  }) {
    // حماية مركزية قطعية (SSOT): منع الزائر وغير الموثق من تعديل حالة السلة أو إضافة منتجات
    final session = ref.read(authSessionProvider);
    if (!session.isAuthenticated || session.isGuest) {
      return false;
    }

    if (item.isOutOfStock) {
      return false;
    }

    final requestedQty = quantity > 0 ? quantity : 1;
    final vText = (variantText ?? '').trim();
    final stableKey =
        (stableVariantId != null && stableVariantId.trim().isNotEmpty)
        ? stableVariantId.trim()
        : vText;
    final realProductId = item.productId;
    final lineId = stableKey.isNotEmpty
        ? '${realProductId}_$stableKey'
        : realProductId;

    // حساب سعر الوحدة المباشر
    final unitPrice = item.salePrice;

    final minQty = item.effectiveMinPurchaseQty;
    final existingIndex = state.items.indexWhere((e) => e.id == lineId);
    final updatedList = List<CartLineItem>.from(state.items);

    final stockLimit = item.stockForVariation(productVariationId);
    if (stockLimit != null && stockLimit <= 0) return false;
    final existingQty = existingIndex == -1
        ? 0
        : updatedList[existingIndex].quantity;
    final maxAllowedTotal = _remainingAllowedQuantity(
      items: state.items,
      product: item,
      productId: realProductId,
      productVariationId: productVariationId,
      excludeLineId: existingIndex == -1 ? null : lineId,
    );
    if (maxAllowedTotal != null && maxAllowedTotal <= 0) return false;

    final remainingToAdd = maxAllowedTotal == null
        ? null
        : maxAllowedTotal - existingQty;
    if (remainingToAdd != null && remainingToAdd <= 0) return false;

    var desiredAdd = requestedQty;
    if (existingIndex == -1 && desiredAdd < minQty) {
      desiredAdd = minQty;
    }
    if (existingIndex == -1 &&
        maxAllowedTotal != null &&
        maxAllowedTotal < minQty) {
      return false;
    }
    final qty = remainingToAdd == null
        ? desiredAdd
        : (desiredAdd > remainingToAdd ? remainingToAdd : desiredAdd);
    if (qty <= 0) return false;

    if (existingIndex == -1) {
      final newLine = CartLineItem(
        id: lineId,
        productId: realProductId,
        title: item.title,
        imageUrl: item.imageUrl,
        unitPrice: unitPrice,
        quantity: qty,
        variantText: vText.isNotEmpty ? vText : null,
        stableVariantId: stableKey.isNotEmpty ? stableKey : null,
        productVariationId: productVariationId,
        rating: (rating != null && rating > 0) ? rating : null,
        reviewsCount: (reviewsCount != null && reviewsCount > 0)
            ? reviewsCount
            : null,
        originalProduct: item,
      );
      updatedList.add(newLine);
    } else {
      final existing = updatedList[existingIndex];
      final merged = existing.copyWith(
        quantity: existing.quantity + qty,
        variantText: vText.isNotEmpty ? vText : existing.variantText,
        stableVariantId: stableKey.isNotEmpty
            ? stableKey
            : existing.stableVariantId,
        productVariationId: productVariationId ?? existing.productVariationId,
      );
      updatedList[existingIndex] = merged;
    }

    state = state.copyWith(items: updatedList);
    unawaited(_persistCurrent());

    // Record low-trust client-side cart add (no-op while flag is disabled).
    final pid = int.tryParse(item.productId);
    if (pid != null && pid > 0) {
      final enqueued = ref.read(discoveryEventQueueProvider).enqueue(
            productId: pid,
            type: DiscoveryClientEventType.addedToCart,
          );
      if (enqueued) {
        ref.read(discoveryEventFlusherProvider).onEventEnqueued(isStrongSignal: true);
      }
    }

    return true;
  }

  /// حذف سطر بالمعرف
  void removeFromCart(String lineId) {
    final target = state.findLine(lineId);
    if (target == null) return;

    final filtered = state.items.where((e) => e.id != target.id).toList();
    state = state.copyWith(items: filtered);
    unawaited(_persistCurrent());

    // Record low-trust client-side cart removal (no-op while flag is disabled).
    final pid = int.tryParse(target.productId);
    if (pid != null && pid > 0) {
      final enqueued = ref.read(discoveryEventQueueProvider).enqueue(
            productId: pid,
            type: DiscoveryClientEventType.removedFromCart,
          );
      if (enqueued) {
        ref.read(discoveryEventFlusherProvider).onEventEnqueued(isStrongSignal: true);
      }
    }
  }

  /// تعديل كمية سطر معين
  void updateQuantity(String lineId, int newQuantity) {
    if (newQuantity <= 0) {
      removeFromCart(lineId);
      return;
    }

    final target = state.findLine(lineId);
    if (target == null) return;

    final minQty = target.originalProduct.effectiveMinPurchaseQty;
    final maxAllowed = _remainingAllowedQuantity(
      items: state.items,
      product: target.originalProduct,
      productId: target.productId,
      productVariationId: target.productVariationId,
      excludeLineId: target.id,
    );

    var boundedQuantity = newQuantity < minQty ? minQty : newQuantity;
    if (maxAllowed != null) {
      if (maxAllowed <= 0) return;
      if (boundedQuantity > maxAllowed) {
        boundedQuantity = maxAllowed;
      }
    }
    if (boundedQuantity <= 0 || boundedQuantity == target.quantity) return;

    final index = state.items.indexWhere((e) => e.id == target.id);
    if (index == -1) return;

    final updatedList = List<CartLineItem>.from(state.items);
    updatedList[index] = updatedList[index].copyWith(quantity: boundedQuantity);

    state = state.copyWith(items: updatedList);
    unawaited(_persistCurrent());
  }

  /// زيادة كمية سطر بمقدار 1
  void incrementQuantity(String lineId) {
    final item = state.findLine(lineId);
    if (item == null) return;
    updateQuantity(lineId, item.quantity + 1);
  }

  /// إنقاص كمية سطر بمقدار 1 مع احترام الحد الأدنى للشراء (الحذف يتم عبر زر الحذف).
  void decrementQuantity(String lineId) {
    final item = state.findLine(lineId);
    if (item == null) return;
    final minQty = item.originalProduct.effectiveMinPurchaseQty;
    if (item.quantity <= minQty) return;
    updateQuantity(lineId, item.quantity - 1);
  }

  /// تفريغ السلة بالكامل
  void clearCart({bool persist = true}) {
    state = const CartState();
    if (persist) {
      unawaited(_persistCurrent());
    }
  }
}

/// موفر حالة السلة الرئيسي [cartProvider]
final cartProvider = NotifierProvider<CartNotifier, CartState>(
  CartNotifier.new,
);

/// متحكم عرض السعر الخادمي الموثق وحمايته من استجابات السباق الزمني [CartQuoteNotifier]
class CartQuoteNotifier extends Notifier<CartQuoteState> {
  ICartRepository get _repo => ref.read(cartRepositoryProvider);

  int _generation = 0;
  int _buildEpoch = 0;
  CancelToken? _cancelToken;
  bool _autoRefreshQueued = false;
  bool _deferredMutationQueued = false;
  bool _deferredClearDeliverySelection = false;
  bool _disposed = false;

  static List<Map<String, dynamic>> serializeCartItems(
    List<CartLineItem> items,
  ) {
    return items
        .map((line) {
          final prodId =
              int.tryParse(line.productId) ??
              int.tryParse(line.productId.replaceAll(RegExp(r'[^0-9]'), ''));
          final varId = line.productVariationId;
          return <String, dynamic>{
            if (varId != null && varId > 0) 'product_variation_id': varId,
            if (prodId != null && prodId > 0) 'product_id': prodId,
            'qty': line.quantity,
          };
        })
        .toList(growable: false);
  }

  static String buildItemsKey(List<CartLineItem> items) {
    if (items.isEmpty) return '';
    return items
        .map((line) {
          final prodId =
              int.tryParse(line.productId) ??
              int.tryParse(line.productId.replaceAll(RegExp(r'[^0-9]'), ''));
          final varId = line.productVariationId;
          return '${prodId ?? ''}:${varId ?? ''}:${line.quantity}';
        })
        .join('|');
  }

  static const String _cachedDeliveryOptionsKey =
      'cart_cached_delivery_options_v1';

  @override
  CartQuoteState build() {
    _disposed = false;
    _deferredMutationQueued = false;
    _deferredClearDeliverySelection = false;
    _autoRefreshQueued = false;

    // عزل الجلسة: أي تسجيل خروج أو تبديل مستخدم يصفر عرض السعر فوراً ويلغي الطلبات الجارية
    ref.watch(
      authSessionProvider.select(
        (s) => '${s.isAuthenticated}:${s.isGuest}:${s.customer?.id ?? ''}',
      ),
    );

    ref.listen<String>(_cartItemsSignatureProvider, (prev, next) {
      if (prev == next) return;
      _onContextMutated();
    });

    ref.listen<int?>(_effectiveQuoteAddressIdProvider, (prev, next) {
      if (prev == next) return;
      _onContextMutated(clearDeliverySelection: true);
    });

    ref.onDispose(() {
      _disposed = true;
      _buildEpoch++;
      _deferredMutationQueued = false;
      _deferredClearDeliverySelection = false;
      _autoRefreshQueued = false;
      _cancelToken?.cancel('CartQuoteNotifier disposed');
      _cancelToken = null;
      _generation++;
    });

    unawaited(_restoreCachedDeliveryOptions());

    return const CartQuoteState();
  }

  Future<void> _restoreCachedDeliveryOptions() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_cachedDeliveryOptionsKey);
      if (raw == null || raw.trim().isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! List) return;
      final options = decoded
          .whereType<Map<String, dynamic>>()
          .map(CartDeliveryOptionModel.fromJson)
          .toList(growable: false);
      if (_disposed ||
          options.isEmpty ||
          state.cachedDeliveryOptions.isNotEmpty) {
        return;
      }
      state = state.copyWith(cachedDeliveryOptions: () => options);
    } catch (_) {
      // Ignore storage failures in tests or restricted environments.
    }
  }

  Future<void> _persistCachedDeliveryOptions(
    List<CartDeliveryOptionModel> options,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(options.map((e) => e.toJson()).toList());
      await prefs.setString(_cachedDeliveryOptionsKey, encoded);
    } catch (_) {
      // Ignore storage failures in tests or restricted environments.
    }
  }

  void _onContextMutated({bool clearDeliverySelection = false}) {
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      _deferredClearDeliverySelection =
          _deferredClearDeliverySelection || clearDeliverySelection;
      if (_deferredMutationQueued) return;
      _deferredMutationQueued = true;
      final capturedEpoch = _buildEpoch;

      Future(() {
        final clearSelection = _deferredClearDeliverySelection;
        _deferredMutationQueued = false;
        _deferredClearDeliverySelection = false;
        if (_disposed || capturedEpoch != _buildEpoch) {
          return;
        }
        _applyContextMutation(clearDeliverySelection: clearSelection);
      });
      return;
    }

    _applyContextMutation(clearDeliverySelection: clearDeliverySelection);
  }

  void _applyContextMutation({bool clearDeliverySelection = false}) {
    final cart = ref.read(cartProvider);
    if (cart.isEmpty) {
      reset();
      return;
    }

    final addrId = ref.read(_effectiveQuoteAddressIdProvider);
    final itemsKey = buildItemsKey(cart.items);
    if (addrId != null && addrId > 0) {
      final matchesLatest = state.matchesContext(
        addressId: addrId,
        itemsKey: itemsKey,
      );
      final isLoadingLatest =
          state.isLoading &&
          state.addressId == addrId &&
          state.requestItemsKey == itemsKey;
      if (matchesLatest || isLoadingLatest) {
        return;
      }
    }

    invalidateQuote(clearDeliverySelection: clearDeliverySelection);

    final session = ref.read(authSessionProvider);
    if (!session.isAuthenticated || session.isGuest) {
      return;
    }

    if (addrId == null || addrId <= 0) {
      return;
    }

    _scheduleAutoRefresh();
  }

  void _scheduleAutoRefresh() {
    if (_autoRefreshQueued) return;
    _autoRefreshQueued = true;

    Future.microtask(() {
      _autoRefreshQueued = false;
      if (_disposed) return;

      final cart = ref.read(cartProvider);
      final session = ref.read(authSessionProvider);
      final addrId = ref.read(_effectiveQuoteAddressIdProvider);
      if (cart.isEmpty ||
          !session.isAuthenticated ||
          session.isGuest ||
          addrId == null ||
          addrId <= 0) {
        return;
      }

      unawaited(
        refreshQuote(
          addressId: addrId,
          couponCode: state.couponCode,
          shippingOptionId: state.shippingOptionId,
          deliveryTypeCode: state.deliveryTypeCode,
          deliveryTypeId: state.deliveryTypeId,
        ),
      );
    });
  }

  /// ضمان حداثة عرض السعر للسلة والعنوان الحاليين عند فتح السلة أو الدفع
  Future<bool> ensureFreshQuote({required int addressId}) async {
    final cart = ref.read(cartProvider);
    if (cart.isEmpty || addressId <= 0) return false;
    final itemsKey = buildItemsKey(cart.items);
    if (state.matchesContext(addressId: addressId, itemsKey: itemsKey)) {
      return true;
    }
    if (state.isLoading &&
        state.addressId == addressId &&
        state.requestItemsKey == itemsKey) {
      return false;
    }
    return refreshQuote(
      addressId: addressId,
      couponCode: state.couponCode,
      shippingOptionId: state.shippingOptionId,
      deliveryTypeCode: state.deliveryTypeCode,
      deliveryTypeId: state.deliveryTypeId,
    );
  }

  /// إبطال صلاحية عرض السعر فور تعديل محتويات السلة أو مدخلات التسعير
  void invalidateQuote({bool clearDeliverySelection = false}) {
    _cancelToken?.cancel('Cart or pricing inputs mutated');
    _cancelToken = null;
    _generation++;

    state = state.copyWith(
      status: CartQuoteStatus.stale,
      generation: _generation,
      shippingOptionId: clearDeliverySelection ? () => null : null,
      deliveryTypeCode: clearDeliverySelection ? () => null : null,
      deliveryTypeId: clearDeliverySelection ? () => null : null,
    );
  }

  /// تصفير عرض السعر بالكامل
  void reset() {
    _cancelToken?.cancel('Reset cart quote');
    _cancelToken = null;
    _generation++;
    state = CartQuoteState(cachedDeliveryOptions: state.cachedDeliveryOptions);
  }

  /// يغير خيار التوصيل محلياً باستخدام الأسعار التي أعادها الخادم مسبقاً.
  /// يرسل CheckoutFlowNotifier معرف الخيار فقط؛ يعيد الخادم حساب السعر عند الإرسال.
  void selectDeliveryTypeLocally(CartDeliveryOptionModel option) {
    if (!state.isValid ||
        !state.deliveryOptions.any((item) => item.code == option.code)) {
      return;
    }
    state = state.copyWith(
      shippingOptionId: () =>
          option.deliveryTypeId > 0 ? option.deliveryTypeId.toString() : null,
      deliveryTypeCode: () => option.code,
      deliveryTypeId: () =>
          option.deliveryTypeId > 0 ? option.deliveryTypeId : null,
    );
  }

  /// Backward-compatible API for callers that explicitly need a fresh server quote.
  Future<bool> selectDeliveryType(
    CartDeliveryOptionModel option, {
    required int addressId,
  }) async {
    return refreshQuote(
      addressId: addressId,
      couponCode: state.couponCode,
      shippingOptionId: option.deliveryTypeId > 0
          ? option.deliveryTypeId.toString()
          : null,
      deliveryTypeCode: option.code,
      deliveryTypeId: option.deliveryTypeId > 0 ? option.deliveryTypeId : null,
    );
  }

  /// طلب إعادة تسعير السلة من خادم Laravel مع الحماية التامة من الاستجابات المتأخرة
  Future<bool> refreshQuote({
    required int addressId,
    String? couponCode,
    String? shippingOptionId,
    String? deliveryTypeCode,
    int? deliveryTypeId,
  }) async {
    final cart = ref.read(cartProvider);
    if (cart.isEmpty) {
      reset();
      return false;
    }

    final quoteItems = serializeCartItems(cart.items);
    final itemsKey = buildItemsKey(cart.items);

    final currentGen = ++_generation;
    final fingerprint =
        'addr:$addressId|items:$itemsKey|c:$couponCode|s:$shippingOptionId|dt:${deliveryTypeCode ?? ''}:${deliveryTypeId ?? ''}|g:$currentGen';

    // إلغاء أي طلب سابق معلق
    _cancelToken?.cancel('Superseded by generation: $currentGen');
    final token = CancelToken();
    _cancelToken = token;

    state = state.copyWith(
      status: CartQuoteStatus.loading,
      generation: currentGen,
      requestFingerprint: () => fingerprint,
      requestItemsKey: () => itemsKey,
      addressId: () => addressId,
      couponCode: () => couponCode,
      shippingOptionId: () => shippingOptionId,
      deliveryTypeCode: () => deliveryTypeCode,
      deliveryTypeId: () => deliveryTypeId,
      errorMessage: () => null,
    );

    try {
      final quote = await _repo.requestCartQuote(
        addressId: addressId,
        items: quoteItems,
        couponCode: couponCode,
        shippingOptionId: shippingOptionId,
        deliveryTypeCode: deliveryTypeCode,
        deliveryTypeId: deliveryTypeId,
        cancelToken: token,
      );

      // حماية الاستجابة المتأخرة: التأكد من مطابقة الجيل وعدم الإلغاء وعدم الخروج من حالة التحميل
      if (_disposed ||
          token.isCancelled ||
          currentGen != _generation ||
          state.status != CartQuoteStatus.loading) {
        return false;
      }

      if (quote != null) {
        final resolvedDelivery = quote.activeDeliveryOption;
        state = state.copyWith(
          status: CartQuoteStatus.valid,
          quote: () => quote,
          addressId: () => quote.addressId ?? addressId,
          couponCode: () => quote.couponCode,
          deliveryTypeCode: () => resolvedDelivery?.code,
          deliveryTypeId: () =>
              (resolvedDelivery != null && resolvedDelivery.deliveryTypeId > 0)
              ? resolvedDelivery.deliveryTypeId
              : null,
          shippingOptionId: () =>
              quote.selectedShippingOption?.id ??
              ((resolvedDelivery != null && resolvedDelivery.deliveryTypeId > 0)
                  ? resolvedDelivery.deliveryTypeId.toString()
                  : null),
          cachedDeliveryOptions: () => quote.deliveryOptions,
          errorMessage: () => null,
        );
        unawaited(_persistCachedDeliveryOptions(quote.deliveryOptions));
        return true;
      } else {
        state = state.copyWith(
          status: CartQuoteStatus.failed,
          errorMessage: () => 'استجابة فارغة من خادم التسعير.',
        );
        return false;
      }
    } catch (e) {
      if (_disposed ||
          token.isCancelled ||
          currentGen != _generation ||
          state.status != CartQuoteStatus.loading) {
        return false;
      }

      state = state.copyWith(
        status: CartQuoteStatus.failed,
        errorMessage: () => ApiErrorUtils.toMessage(e),
      );
      return false;
    }
  }

  /// التحقق من كود الخصم مع الخادم فقط دون أي قبول محلي وإعادة احتساب العرض عند قبوله
  Future<bool> applyCoupon({
    required String code,
    required int addressId,
    String? shippingOptionId,
  }) async {
    final clean = code.trim().toUpperCase();
    if (clean.isEmpty) return false;

    final cart = ref.read(cartProvider);
    final subtotal = state.isValid ? state.subtotal : cart.subtotal;
    try {
      final res = await _repo.validateCoupon(
        couponCode: clean,
        subtotal: subtotal,
      );

      final isValid = res['valid'] == true || res['is_valid'] == true;

      if (isValid) {
        return await refreshQuote(
          addressId: addressId,
          couponCode: clean,
          shippingOptionId: shippingOptionId ?? state.shippingOptionId,
          deliveryTypeCode: state.deliveryTypeCode,
          deliveryTypeId: state.deliveryTypeId,
        );
      }

      state = state.copyWith(
        errorMessage: () => res['message']?.toString() ?? 'كود الخصم غير صالح.',
      );
      return false;
    } catch (e) {
      state = state.copyWith(errorMessage: () => ApiErrorUtils.toMessage(e));
      return false;
    }
  }

  /// إزالة كود الخصم
  Future<bool> removeCoupon({
    required int addressId,
    String? shippingOptionId,
  }) async {
    return await refreshQuote(
      addressId: addressId,
      couponCode: null,
      shippingOptionId: shippingOptionId ?? state.shippingOptionId,
      deliveryTypeCode: state.deliveryTypeCode,
      deliveryTypeId: state.deliveryTypeId,
    );
  }
}

/// موفر عرض السعر الخادمي المعتمد [cartQuoteProvider]
final cartQuoteProvider = NotifierProvider<CartQuoteNotifier, CartQuoteState>(
  CartQuoteNotifier.new,
);

/// موفر الإجمالي الفرعي للسلع في السلة
final cartSubtotalProvider = Provider<double>((ref) {
  return ref.watch(cartProvider).subtotal;
});

/// موفر إجمالي عدد القطع في السلة
final cartItemsCountProvider = Provider<int>((ref) {
  return ref.watch(cartProvider).totalQuantity;
});

/// موفر عدد أسطر السلة
final cartLinesCountProvider = Provider<int>((ref) {
  return ref.watch(cartProvider).linesCount;
});

/// موفر التحقق من فراغ السلة
final isCartEmptyProvider = Provider<bool>((ref) {
  return ref.watch(cartProvider).isEmpty;
});

/// موفر الإجمالي النهائي المعتمد للدفع مع أولوية السيرفر
final cartGrandTotalProvider = Provider<double>((ref) {
  final quote = ref.watch(cartQuoteProvider);
  if (quote.isValid) {
    return quote.grandTotal;
  }
  return ref.watch(cartProvider).subtotal;
});

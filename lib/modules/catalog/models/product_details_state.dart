import 'package:flutter/foundation.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/translations/app_mock_locale_keys.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/product_attribute_group.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/product_color_option.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/product_review.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/product_size_guide.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/products_models.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_product_item.dart';

/// الحالة غير القابلة للتعديل لشاشة تفاصيل المنتج [ProductDetailsState]
@immutable
class ProductDetailsState {
  const ProductDetailsState({
    this.product,
    this.isLoading = false,
    this.errorMessage,
    this.selectedColorId = '',
    this.selectedSize = '',
    this.selectedAttributes = const {},
    this.attributeGroups = const [],
    this.selectedThumb = 0,
    this.quantity = 1,
    this.deliverySelected = 'express',
    this.reviews = const [],
    this.mostPopular = const [],
    this.recommended = const [],
    this.isLoadingSimilar = false,
    this.isFavorite = false,
  });

  final HomeProductItem? product;
  final bool isLoading;
  final String? errorMessage;
  final String selectedColorId;
  final String selectedSize;
  final Map<String, String> selectedAttributes;
  final List<ProductAttributeGroup> attributeGroups;
  final int selectedThumb;
  final int quantity;
  final String deliverySelected;
  final List<ProductReview> reviews;
  final List<HomeProductItem> mostPopular;
  final List<HomeProductItem> recommended;
  final bool isLoadingSimilar;
  final bool isFavorite;

  factory ProductDetailsState.initial() {
    return const ProductDetailsState(
      product: null,
      isLoading: false,
      errorMessage: null,
      selectedColorId: '',
      selectedSize: '',
      selectedAttributes: {},
      attributeGroups: [],
      selectedThumb: 0,
      quantity: 1,
      deliverySelected: 'express',
      reviews: [],
      mostPopular: [],
      recommended: [],
      isLoadingSimilar: false,
      isFavorite: false,
    );
  }

  // =========================================================
  // Getters & Calculations
  // =========================================================
  String get title {
    final value = product?.title.trim() ?? '';
    return value.isEmpty ? Mk.productDefaultTitle.tr : value.tr;
  }

  String get shortDescription {
    return product?.shortDescription?.trim() ?? '';
  }

  String get description {
    final value = product?.description.trim() ?? '';
    return value.isEmpty ? Mk.productDefaultDescription.tr : value.tr;
  }

  String get imageUrl => product?.imageUrl ?? '';

  String get brand => product?.brand ?? '';

  List<ProductVariationItem> get variations => product?.variations ?? const [];

  bool get hasVariations {
    // 1. إذا كان المنتج محدداً من خادم Laravel كمنتج بسيط (hasVariation = false)
    if (product != null && !product!.hasVariation) {
      return false;
    }
    // 2. التحقق من توفر مجموعات خصائص أو متغيرات فعلية قابلة للاختيار
    return attributeGroups.isNotEmpty ||
        variations.isNotEmpty ||
        availableColors.isNotEmpty ||
        availableSizes.isNotEmpty;
  }

  /// المتغير المطابق للمواصفات والسمات المحددة حالياً
  ProductVariationItem? get selectedVariation {
    if (product != null && !product!.hasVariation) return null;
    return product?.findMatchingVariation(
      colorId: selectedColorId,
      colorName: selectedColorOption?.name,
      size: selectedSize,
      attributes: selectedAttributes,
      requireExactMatch: attributeGroups.isNotEmpty,
    );
  }

  /// التحقق مما إذا كان الخيار متوافقاً مع الاختيارات الأخرى أو متوفراً في أي متغير للمجموعات الأساسية
  bool isOptionCompatible(String groupId, String optionId) {
    if (variations.isEmpty) return true;
    final isPrimary =
        attributeGroups.isNotEmpty && attributeGroups.first.id == groupId;
    if (isPrimary) {
      return variations.any(
        (v) => v.combinations.any(
          (c) =>
              c.variationId.toString() == groupId &&
              c.valueId.toString() == optionId,
        ),
      );
    }

    final testAttrs = Map<String, String>.from(selectedAttributes);
    testAttrs[groupId] = optionId;
    return variations.any((v) => v.matches(selectedAttributes: testAttrs));
  }

  /// التحقق من توفر مخزون فعلي (stock_qty > 0) للخيار المحدد
  bool isOptionInStock(String groupId, String optionId) {
    if (variations.isEmpty) return true;
    final isPrimary =
        attributeGroups.isNotEmpty && attributeGroups.first.id == groupId;
    if (isPrimary) {
      return variations.any(
        (v) =>
            v.stockQty > 0 &&
            v.combinations.any(
              (c) =>
                  c.variationId.toString() == groupId &&
                  c.valueId.toString() == optionId,
            ),
      );
    }

    final testAttrs = Map<String, String>.from(selectedAttributes);
    testAttrs[groupId] = optionId;
    return variations.any(
      (v) => v.stockQty > 0 && v.matches(selectedAttributes: testAttrs),
    );
  }

  String get sku {
    final matched = selectedVariation;
    if (matched != null && matched.sku.trim().isNotEmpty) {
      return matched.sku;
    }
    return product?.sku ?? '';
  }

  String get stockText {
    if (variations.isNotEmpty && attributeGroups.isNotEmpty) {
      final matched = selectedVariation;
      if (matched == null) return 'غير متوفر';
      return matched.stockQty > 0 ? '${matched.stockQty} متوفر' : 'غير متوفر';
    }
    final matched = selectedVariation;
    if (matched != null) {
      return matched.stockQty > 0 ? '${matched.stockQty} متوفر' : 'غير متوفر';
    }
    return product?.stockText ?? '';
  }

  bool get isOutOfStock {
    // Simple products use the parent inventory even if a stale API payload
    // happens to include variations.
    if (product != null && !product!.hasVariation) {
      return product!.isOutOfStock;
    }
    if (variations.isNotEmpty) {
      final matched = selectedVariation;
      return matched == null || matched.stockQty <= 0;
    }
    return product?.isOutOfStock ?? false;
  }

  bool get isInStock => !isOutOfStock;

  int? get availableQuantity {
    final current = product;
    if (current == null) return 0;
    if (!current.hasVariation) return current.stockQty;
    if (variations.isNotEmpty) return selectedVariation?.stockQty ?? 0;
    return current.stockQty;
  }

  /// الحد الأدنى الفعلي لشراء المنتج (1 افتراضياً عند عدم تحديد قيمة).
  int get minPurchaseQuantity => product?.effectiveMinPurchaseQty ?? 1;

  /// الحد الأعلى الفعلي لشراء المنتج (null يعني مفتوح بدون حد أقصى للشراء).
  int? get maxPurchaseQuantity => product?.effectiveMaxPurchaseQty;

  /// أقصى كمية مسموح بها للمستخدم في شاشة التفاصيل (الأقل بين المخزون والحد الأعلى للشراء).
  int? get maxAllowedQuantity {
    final stock = availableQuantity;
    final limit = maxPurchaseQuantity;
    if (stock == null) return limit;
    if (limit == null) return stock;
    return stock < limit ? stock : limit;
  }

  /// هل المخزون المتاح أقل من الحد الأدنى المطلوب للشراء؟
  bool get cannotMeetMinPurchaseQty {
    final stock = availableQuantity;
    return stock != null && stock > 0 && stock < minPurchaseQuantity;
  }

  /// نص توضيحي لسياسة حدود الشراء لعرضه للمستخدم عند وجود حد أدنى أو أعلى.
  String? get purchaseLimitText {
    final minQty = minPurchaseQuantity;
    final maxQty = maxPurchaseQuantity;
    final hasMin = minQty > 1;
    final hasMax = maxQty != null;
    if (!hasMin && !hasMax) return null;
    if (hasMax && quantity >= maxQty) {
      return hasMin
          ? 'الحد الأدنى $minQty • وصلت للحد الأعلى ($maxQty)'
          : 'وصلت إلى الحد الأعلى للشراء ($maxQty)';
    }
    if (hasMin && quantity == minQty) {
      return hasMax
          ? 'تم ضبط الكمية على الحد الأدنى ($minQty) • الحد الأعلى $maxQty'
          : 'تم ضبط الكمية على الحد الأدنى ($minQty)';
    }
    if (hasMin && hasMax) {
      return 'الحد الأدنى $minQty • الحد الأعلى $maxQty';
    }
    if (hasMin) {
      return 'الحد الأدنى للشراء $minQty';
    }
    return 'الحد الأعلى للشراء $maxQty';
  }

  /// السعر المتغير ديناميكياً بحسب المتغير (Variation) المحدد
  double get price {
    final matched = selectedVariation;
    if (matched != null && matched.price > 0) {
      return matched.price;
    }
    return product?.price ?? 0;
  }

  int get discount => product?.discountPercent ?? 0;

  bool get hasDiscount => product?.hasDiscount ?? false;

  String? get discountBadgeText => product?.discountBadgeText;

  double get unitPrice =>
      product != null ? product!.salePriceFor(price) : price;

  String get salePriceText => unitPrice.toStringAsFixed(2);
  String get oldPriceText => price.toStringAsFixed(2);

  double get totalPrice => unitPrice * quantity;

  String get totalPriceText => totalPrice.toStringAsFixed(2);

  /// مفتاح مقارنة موحّد للصور (يعتمد على المسار عند توفره لتفادي اختلاف المضيف مثل 127.0.0.1 و 10.0.2.2).
  String _canonicalImageKey(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return '';
    final uri = Uri.tryParse(trimmed);
    if (uri != null && uri.path.isNotEmpty) {
      return uri.hasQuery ? '${uri.path}?${uri.query}' : uri.path;
    }
    return trimmed;
  }

  int _indexOfImageUrl(List<String> gallery, String targetUrl) {
    final exact = gallery.indexOf(targetUrl);
    if (exact >= 0) return exact;
    final targetKey = _canonicalImageKey(targetUrl);
    if (targetKey.isEmpty) return -1;
    for (var i = 0; i < gallery.length; i++) {
      if (_canonicalImageKey(gallery[i]) == targetKey) {
        return i;
      }
    }
    return -1;
  }

  /// يبقي ترتيب صور معرض المنتج الأصلي ثابتاً دون إعادة ترتيب أو تكرار.
  List<String> get images {
    final base = product?.images ?? const <String>[];
    final result = <String>[];

    for (final img in base) {
      final trimmed = img.trim();
      if (trimmed.isNotEmpty && _indexOfImageUrl(result, trimmed) < 0) {
        result.add(trimmed);
      }
    }

    // في حال لم تكن صورة خيار محدد موجودة ضمن المعرض فعلياً، تُضاف في النهاية دون تغيير ترتيب المعرض.
    for (final g in attributeGroups) {
      final optId = selectedAttributes[g.id];
      if (optId == null) continue;
      for (final opt in g.options) {
        final isMatch = opt.id == optId || opt.label == optId;
        final url = (opt.imageUrl ?? '').trim();
        if (isMatch && url.isNotEmpty && _indexOfImageUrl(result, url) < 0) {
          result.add(url);
        }
      }
    }

    if (result.isNotEmpty) return result;
    if (imageUrl.trim().isNotEmpty) return [imageUrl];
    return const [];
  }

  /// رابط الصورة المرتبطة بخيار الصورة/اللون المحدد حالياً (للعرض في السلة والطلب).
  String? get selectedOptionImageUrl {
    String? findFor(bool Function(ProductAttributeGroup g) test) {
      for (final g in attributeGroups) {
        if (!test(g)) continue;
        final optId = selectedAttributes[g.id];
        if (optId == null) continue;
        for (final opt in g.options) {
          final isMatch = opt.id == optId || opt.label == optId;
          final url = (opt.imageUrl ?? '').trim();
          if (isMatch && url.isNotEmpty) return url;
        }
      }
      return null;
    }

    return findFor((g) => g.type == ProductAttributeType.image) ??
        findFor((g) => g.type == ProductAttributeType.color) ??
        findFor(
          (g) =>
              g.type != ProductAttributeType.image &&
              g.type != ProductAttributeType.color,
        );
  }

  /// الفهرس الفعلي للصورة المرتبطة بخيار الصورة/اللون المحدد حالياً داخل [images].
  int get selectedImageIndex {
    final gallery = images;
    if (gallery.isEmpty) return 0;

    final selectedUrl = selectedOptionImageUrl;
    if (selectedUrl != null) {
      final idx = _indexOfImageUrl(gallery, selectedUrl);
      if (idx >= 0) return idx;
    }
    return 0;
  }

  List<String> get variationImages {
    final imgs = images;
    if (imgs.isEmpty) return const [];
    return imgs.take(4).toList();
  }

  List<ProductColorOption> get availableColors {
    final raw = product?.availableColors;
    if (raw == null || raw.isEmpty) return const [];
    return raw
        .where((e) => e.id.trim().isNotEmpty && e.name.trim().isNotEmpty)
        .toList();
  }

  List<String> get availableSizes {
    final raw = product?.availableSizes;
    if (raw == null || raw.isEmpty) return const [];
    return raw.where((e) => e.trim().isNotEmpty).toList();
  }

  ProductColorOption? get selectedColorOption {
    if (selectedColorId.trim().isEmpty) return null;
    for (final color in availableColors) {
      if (color.id == selectedColorId) return color;
    }
    return null;
  }

  List<String> get selectedOptionChips {
    if (attributeGroups.isNotEmpty) {
      final chips = <String>[];
      for (final group in attributeGroups) {
        final optId = selectedAttributes[group.id];
        if (optId != null) {
          for (final opt in group.options) {
            if (opt.id == optId) {
              chips.add(opt.label.tr);
              break;
            }
          }
        }
      }
      if (chips.isNotEmpty) return chips;
    }

    final chips = <String>[];
    final colorName = selectedColorOption?.name.trim() ?? '';
    if (colorName.isNotEmpty) {
      chips.add(colorName.tr);
    }
    if (selectedSize.trim().isNotEmpty) {
      chips.add(selectedSize.trim());
    }
    return chips;
  }

  /// معرف مستقر وغير مترجم للمتغيرات لحماية معرف سطر السلة من تغيير اللغة وترتيب الخصائص
  String get stableVariantKey {
    if (selectedAttributes.isNotEmpty) {
      final sortedKeys = selectedAttributes.keys.toList()..sort();
      final parts = <String>[];
      for (final key in sortedKeys) {
        final val = selectedAttributes[key];
        if (val != null && val.trim().isNotEmpty) {
          parts.add('$key:${val.trim()}');
        }
      }
      if (parts.isNotEmpty) return parts.join('|');
    }

    final parts = <String>[];
    if (selectedColorId.trim().isNotEmpty) {
      parts.add('color:${selectedColorId.trim()}');
    }
    if (selectedSize.trim().isNotEmpty) {
      parts.add('size:${selectedSize.trim()}');
    }
    return parts.join('|');
  }

  String get selectedOptionsSummary {
    if (attributeGroups.isEmpty) {
      final chips = selectedOptionChips;
      return chips.isEmpty ? 'اختر الخيارات' : chips.join(' • ');
    }
    final summaryList = <String>[];
    for (final group in attributeGroups) {
      final optId = selectedAttributes[group.id];
      if (optId != null) {
        for (final opt in group.options) {
          if (opt.id == optId) {
            summaryList.add('${group.name}: ${opt.label}');
            break;
          }
        }
      }
    }
    return summaryList.isEmpty ? 'اختر الخيارات' : summaryList.join(' • ');
  }

  ProductSizeGuide? get sizeGuide => product?.sizeGuide;

  bool get hasSizeGuide {
    // 1. إذا كان المنتج محدداً من خادم Laravel بدون دليل مقاسات (has_size_guide = false)
    if (product != null && !product!.hasSizeGuide) {
      return false;
    }
    // 2. التحقق من توفر بيانات قياسات أو ملاحظات صالحة
    return sizeGuide != null &&
        (sizeGuide!.rows.isNotEmpty ||
            (sizeGuide!.note != null && sizeGuide!.note!.trim().isNotEmpty));
  }

  int get photosCount => images.length;

  bool get hasReviews => reviews.isNotEmpty;

  int get reviewsCount => reviews.length;

  double get averageRating {
    if (reviews.isEmpty) return 0;
    final total = reviews.fold<double>(0, (sum, r) => sum + r.rating);
    return total / reviews.length;
  }

  ProductDetailsState copyWith({
    HomeProductItem? Function()? product,
    bool? isLoading,
    String? Function()? errorMessage,
    String? selectedColorId,
    String? selectedSize,
    Map<String, String>? selectedAttributes,
    List<ProductAttributeGroup>? attributeGroups,
    int? selectedThumb,
    int? quantity,
    String? deliverySelected,
    List<ProductReview>? reviews,
    List<HomeProductItem>? mostPopular,
    List<HomeProductItem>? recommended,
    bool? isLoadingSimilar,
    bool? isFavorite,
  }) {
    return ProductDetailsState(
      product: product != null ? product() : this.product,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage != null ? errorMessage() : this.errorMessage,
      selectedColorId: selectedColorId ?? this.selectedColorId,
      selectedSize: selectedSize ?? this.selectedSize,
      selectedAttributes: selectedAttributes ?? this.selectedAttributes,
      attributeGroups: attributeGroups ?? this.attributeGroups,
      selectedThumb: selectedThumb ?? this.selectedThumb,
      quantity: quantity ?? this.quantity,
      deliverySelected: deliverySelected ?? this.deliverySelected,
      reviews: reviews ?? this.reviews,
      mostPopular: mostPopular ?? this.mostPopular,
      recommended: recommended ?? this.recommended,
      isLoadingSimilar: isLoadingSimilar ?? this.isLoadingSimilar,
      isFavorite: isFavorite ?? this.isFavorite,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ProductDetailsState &&
        other.product == product &&
        other.isLoading == isLoading &&
        other.errorMessage == errorMessage &&
        other.selectedColorId == selectedColorId &&
        other.selectedSize == selectedSize &&
        mapEquals(other.selectedAttributes, selectedAttributes) &&
        listEquals(other.attributeGroups, attributeGroups) &&
        other.selectedThumb == selectedThumb &&
        other.quantity == quantity &&
        other.deliverySelected == deliverySelected &&
        listEquals(other.reviews, reviews) &&
        listEquals(other.mostPopular, mostPopular) &&
        listEquals(other.recommended, recommended) &&
        other.isLoadingSimilar == isLoadingSimilar &&
        other.isFavorite == isFavorite;
  }

  @override
  int get hashCode => Object.hash(
    product,
    isLoading,
    errorMessage,
    selectedColorId,
    selectedSize,
    Object.hashAll(selectedAttributes.entries),
    Object.hashAll(attributeGroups),
    selectedThumb,
    quantity,
    deliverySelected,
    Object.hashAll(reviews),
    Object.hashAll(mostPopular),
    Object.hashAll(recommended),
    isLoadingSimilar,
    isFavorite,
  );
}

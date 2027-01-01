import 'package:rwnaqk_frontend/core/utils/app_image_url_utils.dart';
import 'package:rwnaqk_frontend/core/utils/app_money_utils.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/product_attribute_group.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/product_color_option.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/product_size_guide.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/products_models.dart';

class HomeProductItem {
  final String id;

  /// معرف المنتج الأصلي في الكتالوج، يمنع فقدان هوية المنتج عند استخدام id كـ lineId فريد في السلة
  final String? originalProductId;
  final String? shareCode;
  final String? shareUrl;
  final String title;
  final String imageUrl;
  final double price;
  final int? discountPercent;
  final String? discountType;
  final double? discountValue;
  final bool isNew;
  final String tagKey;

  // ===== تفاصيل المنتج =====
  final String? shortDescription;
  final String description;
  final String? material;
  final String brand;
  final String? categoryId;
  final String sku;
  final String stockText;
  final int? stockQty;
  final int? minPurchaseQty;
  final int? maxPurchaseQty;
  final String soldText;

  final List<String> images;
  final bool hasVariation;
  final bool hasSizeGuide;
  final bool isFlashSale;
  final List<ProductColorOption> availableColors;
  final List<String> availableSizes;
  final ProductSizeGuide? sizeGuide;
  final List<ProductAttributeGroup> attributeGroups;
  final List<ProductVariationItem> variations;

  const HomeProductItem({
    required this.id,
    this.originalProductId,
    this.shareCode,
    this.shareUrl,
    required this.title,
    required this.imageUrl,
    required this.price,
    this.discountPercent,
    this.discountType,
    this.discountValue,
    this.isNew = false,
    this.tagKey = '',
    this.shortDescription,
    this.description = '',
    this.material,
    this.brand = '',
    this.categoryId,
    this.sku = '',
    this.stockText = '',
    this.stockQty,
    this.minPurchaseQty,
    this.maxPurchaseQty,
    this.soldText = '',
    this.images = const [],
    this.hasVariation = false,
    this.hasSizeGuide = false,
    this.isFlashSale = false,
    this.availableColors = const [],
    this.availableSizes = const [],
    this.sizeGuide,
    this.attributeGroups = const [],
    this.variations = const [],
  });

  /// معرف المنتج الحقيقي الدائم
  String get productId =>
      (originalProductId != null && originalProductId!.isNotEmpty)
      ? originalProductId!
      : id;

  bool get isOutOfStock {
    if (stockQty != null) return stockQty! <= 0;
    final normalized = stockText.trim();
    if (normalized.isEmpty) return false;
    return normalized.contains('غير متوفر') ||
        normalized.toLowerCase().contains('out of stock') ||
        normalized == '0';
  }

  /// Inventory for a selected product SKU; simple products use the parent stock.
  int? stockForVariation(int? variationId) {
    if (!hasVariation) return stockQty;
    if (variationId == null) return stockQty;
    for (final variation in variations) {
      if (variation.id == variationId) return variation.stockQty;
    }
    return 0;
  }

  /// الحد الأدنى الفعلي للشراء (1 افتراضياً عند عدم تحديد قيمة صالحة).
  int get effectiveMinPurchaseQty =>
      (minPurchaseQty != null && minPurchaseQty! > 0) ? minPurchaseQty! : 1;

  /// الحد الأعلى الفعلي للشراء (null يعني مفتوح بدون سقف شراء).
  int? get effectiveMaxPurchaseQty =>
      (maxPurchaseQty != null && maxPurchaseQty! > 0) ? maxPurchaseQty : null;

  /// أقصى كمية قابلة للشراء بمراعاة كلٍّ من المخزون المتاح وسقف الشراء الأعلى.
  int? maxPurchasableForVariation(int? variationId) {
    final stock = stockForVariation(variationId);
    final limit = effectiveMaxPurchaseQty;
    if (stock == null) return limit;
    if (limit == null) return stock;
    return stock < limit ? stock : limit;
  }

  bool get isInStock => !isOutOfStock;

  bool get isFixedDiscount =>
      discountType == 'fixed' && discountValue != null && discountValue! > 0;

  bool get hasDiscount =>
      isFixedDiscount || (discountPercent != null && discountPercent! > 0);

  double salePriceFor(double basePrice) {
    if (!hasDiscount || basePrice <= 0) return basePrice;
    if (isFixedDiscount) {
      final discounted = basePrice - discountValue!;
      return discounted > 0 ? discounted : 0.0;
    }
    return basePrice * (1 - (discountPercent ?? 0) / 100);
  }

  double get salePrice => salePriceFor(price);

  String? get discountBadgeText {
    if (!hasDiscount) return null;
    if (isFixedDiscount) {
      return '-${AppMoneyUtils.commaFormat(discountValue!)} ر.ي';
    }
    return '-$discountPercent%';
  }

  HomeProductItem copyWith({
    String? id,
    String? originalProductId,
    String? title,
    String? imageUrl,
    double? price,
    int? discountPercent,
    String? discountType,
    double? discountValue,
    bool? isNew,
    String? tagKey,
    String? shortDescription,
    String? description,
    String? material,
    String? brand,
    String? sku,
    String? stockText,
    int? stockQty,
    int? minPurchaseQty,
    int? maxPurchaseQty,
    String? soldText,
    List<String>? images,
    bool? hasVariation,
    bool? hasSizeGuide,
    bool? isFlashSale,
    List<ProductColorOption>? availableColors,
    List<String>? availableSizes,
    ProductSizeGuide? sizeGuide,
    List<ProductAttributeGroup>? attributeGroups,
    List<ProductVariationItem>? variations,
  }) {
    return HomeProductItem(
      id: id ?? this.id,
      originalProductId: originalProductId ?? this.originalProductId,
      title: title ?? this.title,
      imageUrl: imageUrl ?? this.imageUrl,
      price: price ?? this.price,
      discountPercent: discountPercent ?? this.discountPercent,
      discountType: discountType ?? this.discountType,
      discountValue: discountValue ?? this.discountValue,
      isNew: isNew ?? this.isNew,
      tagKey: tagKey ?? this.tagKey,
      shortDescription: shortDescription ?? this.shortDescription,
      description: description ?? this.description,
      material: material ?? this.material,
      brand: brand ?? this.brand,
      sku: sku ?? this.sku,
      stockText: stockText ?? this.stockText,
      stockQty: stockQty ?? this.stockQty,
      minPurchaseQty: minPurchaseQty ?? this.minPurchaseQty,
      maxPurchaseQty: maxPurchaseQty ?? this.maxPurchaseQty,
      soldText: soldText ?? this.soldText,
      images: images ?? this.images,
      hasVariation: hasVariation ?? this.hasVariation,
      hasSizeGuide: hasSizeGuide ?? this.hasSizeGuide,
      isFlashSale: isFlashSale ?? this.isFlashSale,
      availableColors: availableColors ?? this.availableColors,
      availableSizes: availableSizes ?? this.availableSizes,
      sizeGuide: sizeGuide ?? this.sizeGuide,
      attributeGroups: attributeGroups ?? this.attributeGroups,
      variations: variations ?? this.variations,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'originalProductId': originalProductId,
      'title': title,
      'imageUrl': imageUrl,
      'price': price,
      'discountPercent': discountPercent,
      'discountType': discountType,
      'discount_type': discountType,
      'discountValue': discountValue,
      'discount_value': discountValue,
      'isNew': isNew,
      'tagKey': tagKey,
      'shortDescription': shortDescription,
      'description': description,
      'material': material,
      'brand': brand,
      'sku': sku,
      'stockText': stockText,
      'stockQty': stockQty,
      'stock_qty': stockQty,
      'minPurchaseQty': minPurchaseQty,
      'min_purchase_qty': minPurchaseQty,
      'maxPurchaseQty': maxPurchaseQty,
      'max_purchase_qty': maxPurchaseQty,
      'soldText': soldText,
      'images': images,
      'hasVariation': hasVariation,
      'has_variation': hasVariation,
      'hasSizeGuide': hasSizeGuide,
      'has_size_guide': hasSizeGuide,
      'isFlashSale': isFlashSale,
      'is_flash_sale': isFlashSale,
      'availableColors': availableColors.map((e) => e.toMap()).toList(),
      'availableSizes': availableSizes,
      'sizeGuide': sizeGuide?.toMap(),
      'attributeGroups': attributeGroups.map((e) => e.toMap()).toList(),
      'variations': variations.map((e) => e.toJson()).toList(),
    };
  }

  /// البحث عن المتغير المطابق لاختيارات المستخدم الحالية (اللون، المقاس، أو أي خصائص مخصصة)
  ProductVariationItem? findMatchingVariation({
    String? colorId,
    String? colorName,
    String? size,
    Map<String, String>? attributes,
    bool requireExactMatch = false,
  }) {
    if (variations.isEmpty) return null;

    final hasColor =
        (colorId != null && colorId.isNotEmpty) ||
        (colorName != null && colorName.isNotEmpty);
    final hasSize = size != null && size.isNotEmpty;
    final hasAttrs =
        attributes != null && attributes.values.any((v) => v.trim().isNotEmpty);

    if (!hasColor && !hasSize && !hasAttrs) {
      return null;
    }

    // 1. مطابقة تامة لجميع الخصائص المحددة
    for (final v in variations) {
      if (v.matches(
        selectedColorId: colorId,
        selectedColorName: colorName,
        selectedSize: size,
        selectedAttributes: attributes,
      )) {
        return v;
      }
    }

    if (requireExactMatch) {
      return null;
    }

    // 2. إذا لم يتوفر تطابق تام، نختار المتغير الأقرب (الأعلى تطابقاً مع الخصائص المحددة)
    ProductVariationItem? bestMatch;
    int maxMatches = 0;

    for (final v in variations) {
      int score = 0;
      for (final combo in v.combinations) {
        final varIdStr = combo.variationId.toString();
        final varName = combo.variationName.trim();
        final varNameLower = varName.toLowerCase();

        final selectedVal =
            attributes?[varIdStr] ??
            attributes?[varName] ??
            attributes?[varNameLower] ??
            (varNameLower.contains('color') || varNameLower.contains('لون')
                ? (colorId ?? colorName)
                : null) ??
            (varNameLower.contains('size') || varNameLower.contains('مقاس')
                ? size
                : null);

        if (selectedVal != null && selectedVal.isNotEmpty) {
          final target = selectedVal.trim().toLowerCase();
          if (combo.valueId.toString() == selectedVal ||
              combo.valueName.trim().toLowerCase() == target ||
              combo.valueColor.trim().toLowerCase() == target) {
            score++;
          }
        }
      }

      if (score > maxMatches) {
        maxMatches = score;
        bestMatch = v;
      }
    }

    return bestMatch;
  }

  static String resolveImageUrl(String? raw) =>
      AppImageUrlUtils.resolveImageUrl(raw);

  factory HomeProductItem.fromMap(Map<String, dynamic> map) =>
      HomeProductItem.fromJson(map);

  factory HomeProductItem.fromJson(Map<String, dynamic> json) {
    final rawImagesList = <String>[];

    void addUrl(dynamic raw) {
      if (raw == null) return;
      String? candidate;
      if (raw is String) {
        candidate = raw;
      } else if (raw is Map) {
        candidate =
            raw['url']?.toString() ??
            raw['original_url']?.toString() ??
            raw['full_url']?.toString() ??
            raw['thumb']?.toString() ??
            raw['thumb300']?.toString() ??
            raw['image_path']?.toString() ??
            raw['feature_image']?.toString() ??
            raw['file_name']?.toString();
      }
      if (candidate != null && candidate.trim().isNotEmpty) {
        final u = resolveImageUrl(candidate);
        if (u.isNotEmpty && !rawImagesList.contains(u)) {
          rawImagesList.add(u);
        }
      }
    }

    // 1. Feature image
    final rawImageUrl =
        (json['imageUrl'] ?? json['feature_image'] ?? json['image_url'])
            ?.toString();
    addUrl(rawImageUrl);

    // 2. Images list (strings or maps)
    if (json['images'] is List) {
      for (final e in json['images'] as List) {
        addUrl(e);
      }
    }

    // 3. Gallery list (strings or maps from ProductShowResource / ProductGalleryMediaResource)
    if (json['gallery'] is List) {
      for (final e in json['gallery'] as List) {
        addUrl(e);
      }
    }

    // 4. Gallery media collection
    if (json['gallery_media'] is List) {
      for (final e in json['gallery_media'] as List) {
        addUrl(e);
      }
    }

    // 5. Gallery URLs
    if (json['gallery_urls'] is List) {
      for (final e in json['gallery_urls'] as List) {
        addUrl(e);
      }
    }

    // 6. Media collection
    if (json['media'] is List) {
      for (final e in json['media'] as List) {
        addUrl(e);
      }
    }

    final finalImageUrl = resolveImageUrl(
      rawImageUrl ?? (rawImagesList.isNotEmpty ? rawImagesList.first : ''),
    );

    final rawPrice = json['price'] ?? json['min_price'] ?? 0;
    final parsedPrice = rawPrice is num
        ? rawPrice.toDouble()
        : double.tryParse(rawPrice.toString()) ?? 0.0;

    return HomeProductItem(
      id: (json['id'] ?? '').toString(),
      originalProductId: (json['originalProductId'] ?? json['product_id'])
          ?.toString(),
      shareCode: json['share_code']?.toString(),
      shareUrl: json['share_url']?.toString(),
      title: (json['title'] ?? json['name'] ?? '').toString(),
      imageUrl: finalImageUrl,
      price: parsedPrice,
      discountPercent: json['discountPercent'] != null
          ? int.tryParse(json['discountPercent'].toString())
          : json['discount_percent'] != null
          ? int.tryParse(json['discount_percent'].toString())
          : null,
      discountType: (json['discountType'] ?? json['discount_type'])?.toString(),
      discountValue: () {
        final raw =
            json['discountValue'] ??
            json['discount_value'] ??
            json['discount_amount'];
        if (raw == null) return null;
        return raw is num ? raw.toDouble() : double.tryParse(raw.toString());
      }(),
      isNew: json['isNew'] == true || json['is_new'] == true,
      isFlashSale:
          json['isFlashSale'] == true ||
          json['is_flash_sale'] == true ||
          json['isFlashSale'] == 1 ||
          json['is_flash_sale'] == 1,
      tagKey: (json['tagKey'] ?? json['tag_key'] ?? '').toString(),
      shortDescription:
          json['short_description']?.toString() ??
          json['shortDescription']?.toString(),
      description: (json['description'] ?? '').toString(),
      material: json['material']?.toString(),
      brand: json['brand'] is Map
          ? (json['brand']['name'] ?? '').toString()
          : (json['brand'] ?? '').toString(),
      categoryId: () {
        final direct = json['category_id'] ?? json['categoryId'];
        if (direct != null && direct.toString().trim().isNotEmpty) {
          return direct.toString().trim();
        }
        final cats = json['categories'];
        if (cats is List && cats.isNotEmpty) {
          final first = cats.first;
          if (first is Map && first['id'] != null) {
            final idStr = first['id'].toString().trim();
            if (idStr.isNotEmpty) return idStr;
          } else if (first != null && first.toString().trim().isNotEmpty) {
            return first.toString().trim();
          }
        }
        return null;
      }(),
      sku: (json['sku'] ?? '').toString(),
      stockText:
          (json['stockText'] ??
                  (json['stock_qty'] != null
                      ? '${json['stock_qty']} متوفر'
                      : ''))
              .toString(),
      stockQty: () {
        final raw = json['stock_qty'] ?? json['stockQty'];
        if (raw == null) return null;
        return raw is num ? raw.toInt() : int.tryParse(raw.toString());
      }(),
      minPurchaseQty: () {
        final raw = json['min_purchase_qty'] ?? json['minPurchaseQty'];
        if (raw == null) return null;
        final parsed = raw is num ? raw.toInt() : int.tryParse(raw.toString());
        return (parsed != null && parsed > 0) ? parsed : null;
      }(),
      maxPurchaseQty: () {
        final raw = json['max_purchase_qty'] ?? json['maxPurchaseQty'];
        if (raw == null) return null;
        final parsed = raw is num ? raw.toInt() : int.tryParse(raw.toString());
        return (parsed != null && parsed > 0) ? parsed : null;
      }(),
      soldText: (json['soldText'] ?? '').toString(),
      images: rawImagesList,
      hasVariation: () {
        final val = json['has_variation'] ?? json['hasVariation'];
        if (val != null) {
          if (val is bool) return val;
          if (val is num) return val != 0;
          final s = val.toString().trim().toLowerCase();
          return s == 'true' || s == '1';
        }
        return json['variations'] is List &&
            (json['variations'] as List).isNotEmpty;
      }(),
      availableColors: () {
        final raw = json['availableColors'] ?? json['colors'];
        if (raw is List) {
          return raw
              .whereType<Map>()
              .map(
                (e) => ProductColorOption.fromMap(Map<String, dynamic>.from(e)),
              )
              .toList();
        }
        return const <ProductColorOption>[];
      }(),
      availableSizes: () {
        final raw = json['availableSizes'] ?? json['sizes'];
        if (raw is List) {
          return raw
              .map((e) => e?.toString() ?? '')
              .where((e) => e.isNotEmpty)
              .toList();
        }
        return const <String>[];
      }(),
      hasSizeGuide: () {
        final val = json['has_size_guide'] ?? json['hasSizeGuide'];
        if (val != null) {
          if (val is bool) return val;
          if (val is num) return val != 0;
          final s = val.toString().trim().toLowerCase();
          return s == 'true' || s == '1';
        }
        final guide = ProductSizeGuide.tryParse(
          json['size_guide'] ?? json['sizeGuide'],
        );
        return guide != null &&
            (guide.rows.isNotEmpty ||
                (guide.note != null && guide.note!.trim().isNotEmpty));
      }(),
      sizeGuide: ProductSizeGuide.tryParse(
        json['size_guide'] ?? json['sizeGuide'],
      ),
      attributeGroups: () {
        final raw = json['attribute_groups'] ?? json['attributeGroups'];
        if (raw is List && raw.isNotEmpty) {
          return raw
              .whereType<Map>()
              .map(
                (e) =>
                    ProductAttributeGroup.fromMap(Map<String, dynamic>.from(e)),
              )
              .toList();
        }

        // استخراج المجموعات ديناميكياً من variations.combinations إن لم تكن متوفرة كحقل منفصل
        final vars = (json['variations'] as List?)?.whereType<Map>().toList();
        if (vars != null && vars.isNotEmpty) {
          final groupsMap = <String, Map<String, dynamic>>{};
          for (final v in vars) {
            final combos =
                (v['combinations'] as List?)?.whereType<Map>().toList() ??
                const [];
            for (final c in combos) {
              final vId = (c['variation_id'] ?? c['id'] ?? '').toString();
              final vName = (c['variation_name'] ?? c['name'] ?? '').toString();
              final vType = (c['variation_type'] ?? c['type'] ?? 'text')
                  .toString();
              final valId = (c['value_id'] ?? '').toString();
              final valName = (c['value_name'] ?? '').toString();
              final valColor = (c['value_color'] ?? c['value'] ?? '')
                  .toString();
              final rawImgUrl = (c['image_url'] ?? c['imageUrl'])?.toString();
              final resolvedOptImg =
                  (rawImgUrl != null && rawImgUrl.trim().isNotEmpty)
                      ? resolveImageUrl(rawImgUrl)
                      : null;
              final imgUrl =
                  (resolvedOptImg != null && resolvedOptImg.isNotEmpty)
                      ? resolvedOptImg
                      : null;

              if (vId.isEmpty && vName.isEmpty) continue;
              final key = vId.isNotEmpty ? vId : vName;

              groupsMap.putIfAbsent(
                key,
                () => {
                  'id': key,
                  'name': vName.isNotEmpty ? vName : key,
                  'type': vType,
                  'options': <Map<String, dynamic>>[],
                },
              );

              final opts =
                  groupsMap[key]!['options'] as List<Map<String, dynamic>>;
              if (!opts.any((o) => o['id'] == valId || o['label'] == valName)) {
                opts.add({
                  'id': valId.isNotEmpty ? valId : valName,
                  'label': valName,
                  'value': valColor,
                  'imageUrl': imgUrl,
                });
              }
            }
          }

          if (groupsMap.isNotEmpty) {
            return groupsMap.values
                .map((m) => ProductAttributeGroup.fromMap(m))
                .toList();
          }
        }

        return const <ProductAttributeGroup>[];
      }(),
      variations: () {
        final raw = json['variations'];
        if (raw is List) {
          return raw
              .whereType<Map>()
              .map(
                (e) =>
                    ProductVariationItem.fromJson(Map<String, dynamic>.from(e)),
              )
              .toList();
        }
        return const <ProductVariationItem>[];
      }(),
    );
  }
}

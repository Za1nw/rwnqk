import 'package:flutter/foundation.dart';
import 'package:rwnaqk_frontend/modules/search/utils/arabic_normalizer.dart';

/// نوع اقتراح البحث المنظم في رونقك.
enum SearchSuggestionType {
  product,
  category,
  brand,
  tag,
  query;

  static SearchSuggestionType fromString(String? raw) {
    switch ((raw ?? '').trim().toLowerCase()) {
      case 'product':
        return SearchSuggestionType.product;
      case 'category':
        return SearchSuggestionType.category;
      case 'brand':
        return SearchSuggestionType.brand;
      case 'tag':
        return SearchSuggestionType.tag;
      default:
        return SearchSuggestionType.query;
    }
  }

  String get badgeLabel {
    switch (this) {
      case SearchSuggestionType.product:
        return 'منتج';
      case SearchSuggestionType.category:
        return 'فئة';
      case SearchSuggestionType.brand:
        return 'ماركة';
      case SearchSuggestionType.tag:
        return 'وسم';
      case SearchSuggestionType.query:
        return 'بحث';
    }
  }

  bool get isStructured => this != SearchSuggestionType.query;
}

/// نموذج عنصر اقتراح بحث منظم يدعم:
/// `product`، `category`، `brand`، `tag`، مع توافق آمن للـ `String` القديم.
@immutable
class SearchSuggestionItem {
  const SearchSuggestionItem({
    required this.type,
    required this.name,
    this.id,
    this.slug,
    this.imageUrl,
  });

  final SearchSuggestionType type;
  final int? id;
  final String name;
  final String? slug;
  final String? imageUrl;

  bool get isStructured => type.isStructured && id != null && id! > 0;

  String get dedupeKey {
    if (isStructured) {
      return '${type.name}:$id';
    }
    return 'query:${ArabicNormalizer.normalize(name)}';
  }

  factory SearchSuggestionItem.fromLegacyString(String value) {
    return SearchSuggestionItem(
      type: SearchSuggestionType.query,
      name: value.trim(),
    );
  }

  /// تحليل آمن لبيانات JSON (Map أو String) مع تجاهل القيم الفارغة والأنواع غير المعروفة.
  static SearchSuggestionItem? tryParse(dynamic raw) {
    if (raw == null) return null;

    if (raw is String) {
      final trimmed = raw.trim();
      if (trimmed.isEmpty) return null;
      return SearchSuggestionItem.fromLegacyString(trimmed);
    }

    if (raw is Map) {
      final map = Map<String, dynamic>.from(raw);
      final name = (map['name'] ?? map['title'] ?? '').toString().trim();
      if (name.isEmpty) return null;

      final type = SearchSuggestionType.fromString(map['type']?.toString());
      final rawId = map['id'];
      final id = rawId is int
          ? rawId
          : (rawId != null ? int.tryParse(rawId.toString()) : null);
      final rawSlug = map['slug']?.toString().trim();
      final slug = (rawSlug != null && rawSlug.isNotEmpty) ? rawSlug : null;
      final rawImage = (map['image_url'] ?? map['imageUrl'])?.toString().trim();
      final imageUrl =
          (rawImage != null && rawImage.isNotEmpty) ? rawImage : null;

      return SearchSuggestionItem(
        type: type,
        id: (id != null && id > 0) ? id : null,
        name: name,
        slug: slug,
        imageUrl: imageUrl,
      );
    }

    return null;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is SearchSuggestionItem &&
        other.type == type &&
        other.id == id &&
        other.name == name &&
        other.slug == slug &&
        other.imageUrl == imageUrl;
  }

  @override
  int get hashCode => Object.hash(type, id, name, slug, imageUrl);
}

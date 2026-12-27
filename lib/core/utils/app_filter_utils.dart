import 'package:rwnaqk_frontend/modules/catalog/data/models/filter_facets_model.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/repositories/products_repository.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/app_filter_sheet.dart';

class AppFilterUtils {
  AppFilterUtils._();

  static Future<List<CategoryFacetItem>> loadCategoryLevel(
    IProductsRepository repo,
    int? parentId, {
    List<CategoryFacetItem>? facetCounts,
  }) async {
    final items = await repo.getCategories(
      parentId: parentId?.toString() ?? 'null',
    );
    final countsById = <int, int>{
      if (facetCounts != null)
        for (final c in facetCounts) c.id: c.docCount,
    };

    return items.map((item) {
      final id = int.tryParse(item.id) ?? 0;
      return CategoryFacetItem(
        id: id,
        name: item.name,
        parentId: item.parentId != null ? int.tryParse(item.parentId!) : null,
        docCount: countsById[id] ?? item.count,
        hasChildren: item.hasChildren,
      );
    }).toList();
  }

  static Future<List<CategoryFacetItem>> loadCategoryAncestors(
    IProductsRepository repo,
    int categoryId, {
    List<CategoryFacetItem>? facetCounts,
  }) async {
    final items = await repo.getCategoryAncestors(categoryId.toString());
    final countsById = <int, int>{
      if (facetCounts != null)
        for (final c in facetCounts) c.id: c.docCount,
    };

    return items.map((item) {
      final id = int.tryParse(item.id) ?? 0;
      return CategoryFacetItem(
        id: id,
        name: item.name,
        parentId: item.parentId != null ? int.tryParse(item.parentId!) : null,
        docCount: countsById[id] ?? item.count,
        hasChildren: item.hasChildren,
      );
    }).toList();
  }

  static Future<List<BrandFacetItem>> loadBrands(
    IProductsRepository repo, {
    String? search,
  }) {
    return repo.getBrands(search: search);
  }

  static int countActive(
    AppFilterResult result, [
    PriceRangeFacet? defaultPriceRange,
  ]) {
    int count = 0;

    if (result.selectedCategories.isNotEmpty) {
      count += result.selectedCategories.length;
    }

    if (result.selectedBrandIds.isNotEmpty) {
      count += result.selectedBrandIds.length;
    }

    for (final values in result.selectedAttributes.values) {
      count += values.length;
    }

    if (result.inStockOnly) count++;
    if (result.discountOnly) count++;

    if (defaultPriceRange != null) {
      if (result.priceRange.start > defaultPriceRange.min + 0.01 ||
          result.priceRange.end < defaultPriceRange.max - 0.01) {
        count++;
      }
    } else if (result.priceRange.start > 0.01 ||
        result.priceRange.end < 499.99) {
      count++;
    }

    return count;
  }
}
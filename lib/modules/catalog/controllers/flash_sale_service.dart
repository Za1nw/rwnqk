import 'package:rwnaqk_frontend/modules/home/data/models/home_product_item.dart';

/// خدمة حسابات ومطابقة خصومات التخفيضات الكبرى [FlashSaleService]
class FlashSaleService {
  List<int> get discounts => const [0, 10, 20, 30, 40, 50];

  List<HomeProductItem> filterByDiscount(
    List<HomeProductItem> items,
    int selectedDiscount,
  ) {
    // حصر العروض حصراً على المنتجات التي تملك خصماً فعلياً نشطاً (لا يكفي isFlashSale وحده)
    final discountedItems = items.where((p) => p.hasDiscount).toList();

    if (selectedDiscount <= 0) return discountedItems;
    return discountedItems
        .where((p) => (p.discountPercent ?? 0) >= selectedDiscount)
        .toList();
  }
}

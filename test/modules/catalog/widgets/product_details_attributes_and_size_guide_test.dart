import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/product_attribute_group.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/product_size_guide.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/products_models.dart';
import 'package:rwnaqk_frontend/modules/catalog/models/product_details_state.dart';
import 'package:rwnaqk_frontend/modules/catalog/providers/catalog_providers.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/product_attribute_selector.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/product_details_header_info.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/product_size_guide_sheet.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/product_specifications_card.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_product_item.dart';
import 'package:rwnaqk_frontend/modules/wishlist/widgets/wishlist_item_tile.dart';

class _TestProductDetailsNotifier extends ProductDetailsNotifier {
  _TestProductDetailsNotifier(super.productId, this._initialState);
  final ProductDetailsState _initialState;

  @override
  ProductDetailsState build() => _initialState;
}

void main() {
  const colorGroup = ProductAttributeGroup(
    id: '1',
    name: 'Color',
    type: ProductAttributeType.color,
    options: [
      ProductAttributeOption(
        id: '5',
        label: 'Black',
        value: '#000000',
        imageUrl: 'https://example.com/black.jpg',
      ),
      ProductAttributeOption(
        id: '105',
        label: 'كحلي',
        value: '#1B263B',
        imageUrl: 'https://example.com/navy.jpg',
      ),
    ],
  );

  const sizeGroup = ProductAttributeGroup(
    id: '2',
    name: 'Size',
    type: ProductAttributeType.text,
    options: [
      ProductAttributeOption(id: '7', label: 'M'),
      ProductAttributeOption(id: '8', label: 'L'),
      ProductAttributeOption(id: '9', label: 'XL'),
    ],
  );

  const materialGroup = ProductAttributeGroup(
    id: '3',
    name: 'Material',
    type: ProductAttributeType.text,
    options: [ProductAttributeOption(id: '11', label: 'قطن')],
  );

  const variations = [
    ProductVariationItem(
      id: 338,
      sku: 'SKU-BLK-M',
      price: 14500,
      stockQty: 12,
      combinations: [
        ProductVariationCombination(
          variationId: 1,
          variationName: 'Color',
          valueId: 5,
          valueName: 'Black',
          valueColor: '#000000',
        ),
        ProductVariationCombination(
          variationId: 2,
          variationName: 'Size',
          valueId: 7,
          valueName: 'M',
          valueColor: 'M',
        ),
        ProductVariationCombination(
          variationId: 3,
          variationName: 'Material',
          valueId: 11,
          valueName: 'قطن',
          valueColor: 'Cotton',
        ),
      ],
    ),
    ProductVariationItem(
      id: 339,
      sku: 'SKU-BLK-L',
      price: 14500,
      stockQty: 0, // Out of stock
      combinations: [
        ProductVariationCombination(
          variationId: 1,
          variationName: 'Color',
          valueId: 5,
          valueName: 'Black',
          valueColor: '#000000',
        ),
        ProductVariationCombination(
          variationId: 2,
          variationName: 'Size',
          valueId: 8,
          valueName: 'L',
          valueColor: 'L',
        ),
        ProductVariationCombination(
          variationId: 3,
          variationName: 'Material',
          valueId: 11,
          valueName: 'قطن',
          valueColor: 'Cotton',
        ),
      ],
    ),
    ProductVariationItem(
      id: 341,
      sku: 'SKU-NVY-XL',
      price: 15500,
      stockQty: 24,
      combinations: [
        ProductVariationCombination(
          variationId: 1,
          variationName: 'Color',
          valueId: 105,
          valueName: 'كحلي',
          valueColor: '#1B263B',
        ),
        ProductVariationCombination(
          variationId: 2,
          variationName: 'Size',
          valueId: 9,
          valueName: 'XL',
          valueColor: 'XL',
        ),
        ProductVariationCombination(
          variationId: 3,
          variationName: 'Material',
          valueId: 11,
          valueName: 'قطن',
          valueColor: 'Cotton',
        ),
      ],
    ),
  ];

  test('ProductSizeGuide.tryParse parses pipe-delimited backend strings and rejects empty', () {
    final parsed = ProductSizeGuide.tryParse(
      'S: الخصر 76 سم | M: الخصر 82 سم | L: الخصر 88 سم',
    );
    expect(parsed, isNotNull);
    expect(parsed!.rows.length, 3);
    expect(parsed.rows[0].size, 'S');
    expect(parsed.rows[0].getVal('guide'), 'الخصر 76 سم');
    expect(ProductSizeGuide.tryParse('null'), isNull);
    expect(ProductSizeGuide.tryParse(''), isNull);
  });

  test('ProductDetailsState variation matching, stock, image, and impossible combo guard', () {
    final guide = ProductSizeGuide.tryParse('M: 82 سم | XL: 94 سم');
    final product = HomeProductItem(
      id: '52',
      title: 'بنطال تشينو',
      imageUrl: 'https://example.com/default.jpg',
      price: 14000,
      hasVariation: true,
      hasSizeGuide: true,
      sizeGuide: guide,
      variations: variations,
      attributeGroups: const [colorGroup, sizeGroup, materialGroup],
    );

    final state = ProductDetailsState(
      product: product,
      attributeGroups: const [colorGroup, sizeGroup, materialGroup],
      selectedAttributes: const {'1': '5', '2': '7', '3': '11'},
      selectedColorId: '5',
      selectedSize: 'M',
    );

    expect(state.hasSizeGuide, isTrue);
    expect(state.price, 14500);
    expect(state.stockText, '12 متوفر');
    expect(state.images.first, 'https://example.com/black.jpg');

    // L is compatible with Black but out of stock; XL is NOT compatible with Black
    expect(state.isOptionCompatible('2', '8'), isTrue);
    expect(state.isOptionInStock('2', '8'), isFalse);
    expect(state.isOptionCompatible('2', '9'), isFalse);

    // Impossible combination (Black + XL) -> exact match returns null, never wrong variation's price/stock
    final impossibleState = state.copyWith(
      selectedAttributes: const {'1': '5', '2': '9', '3': '11'},
    );
    expect(impossibleState.selectedVariation, isNull);
    expect(impossibleState.stockText, 'غير متوفر');
  });

  test('ProductDetailsNotifier.selectAttribute re-evaluates incompatible size when color changes', () {
    final product = HomeProductItem(
      id: '52',
      title: 'بنطال تشينو',
      imageUrl: '',
      price: 14000,
      hasVariation: true,
      variations: variations,
      attributeGroups: const [colorGroup, sizeGroup, materialGroup],
    );

    final container = ProviderContainer(
      overrides: [
        productDetailsFamily('52').overrideWith(
          () => _TestProductDetailsNotifier(
            '52',
            ProductDetailsState(
              product: product,
              attributeGroups: const [colorGroup, sizeGroup, materialGroup],
              selectedAttributes: const {'1': '5', '2': '7', '3': '11'},
              selectedColorId: '5',
              selectedSize: 'M',
            ),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);

    final notifier = container.read(productDetailsFamily('52').notifier);

    // Switch Color to كحلي (105) -> Size should auto-switch from M (7) to XL (9)
    notifier.selectAttribute('1', '105');
    final updated = container.read(productDetailsFamily('52'));
    expect(updated.selectedAttributes['1'], '105');
    expect(updated.selectedAttributes['2'], '9');
    expect(updated.selectedSize, 'XL');
    expect(updated.price, 15500);
    expect(updated.stockText, '24 متوفر');
    expect(updated.images.first, 'https://example.com/navy.jpg');
  });

  testWidgets(
    'Size Guide button shows only when size group + valid size guide exist, and opens sheet at 320px RTL',
    (tester) async {
      final guide = ProductSizeGuide.tryParse('M: 82 سم | XL: 94 سم');
      await tester.binding.setSurfaceSize(const Size(320, 780));

      // 1. Has Size group + valid guide -> button appears & opens sheet
      await tester.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: Builder(
                builder: (context) => ProductAttributeSelector(
                  groups: const [colorGroup, sizeGroup, materialGroup],
                  selectedAttributes: const {'1': '5', '2': '7', '3': '11'},
                  hasSizeGuide: true,
                  onSizeGuideTap: () => ProductSizeGuideSheet.show(
                    context,
                    sizeGuide: guide,
                    currentSelectedSize: 'M',
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.straighten_rounded), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byIcon(Icons.straighten_rounded));
      await tester.pumpAndSettle();
      expect(find.byType(ProductSizeGuideSheet), findsOneWidget);
      expect(find.text('82 سم'), findsOneWidget);
      await tester.tap(find.text('إغلاق الدليل'));
      await tester.pumpAndSettle();

      // 2. Has Size group + NO guide -> button hidden
      await tester.pumpWidget(
        const MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: ProductAttributeSelector(
                groups: [colorGroup, sizeGroup],
                selectedAttributes: {'1': '5', '2': '7'},
                hasSizeGuide: false,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byIcon(Icons.straighten_rounded), findsNothing);

      // 3. NO Size group (only Color & Material) even if hasSizeGuide=true -> button hidden
      await tester.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: ProductAttributeSelector(
                groups: const [colorGroup, materialGroup],
                selectedAttributes: const {'1': '5', '3': '11'},
                hasSizeGuide: true,
                onSizeGuideTap: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byIcon(Icons.straighten_rounded), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.binding.setSurfaceSize(null);
    },
  );

  testWidgets(
    'Out-of-stock options are disabled in ProductAttributeSelector and rejected in selectAttribute',
    (tester) async {
      final product = HomeProductItem(
        id: '52',
        title: 'بنطال تشينو',
        imageUrl: '',
        price: 14000,
        hasVariation: true,
        variations: variations,
        attributeGroups: const [colorGroup, sizeGroup, materialGroup],
      );

      final container = ProviderContainer(
        overrides: [
          productDetailsFamily('52').overrideWith(
            () => _TestProductDetailsNotifier(
              '52',
              ProductDetailsState(
                product: product,
                attributeGroups: const [colorGroup, sizeGroup, materialGroup],
                selectedAttributes: const {'1': '5', '2': '7', '3': '11'},
                selectedColorId: '5',
                selectedSize: 'M',
              ),
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(productDetailsFamily('52').notifier);

      // L (id '8') has stockQty: 0 for Black (id '5') -> selectAttribute must ignore it
      notifier.selectAttribute('2', '8');
      final afterAttempt = container.read(productDetailsFamily('52'));
      expect(afterAttempt.selectedAttributes['2'], '7');
      expect(afterAttempt.selectedSize, 'M');

      String? tappedOptionId;
      await tester.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: ProductAttributeSelector(
                groups: const [colorGroup, sizeGroup],
                selectedAttributes: const {'1': '5', '2': '7'},
                isOptionCompatible: (groupId, optionId) =>
                    !(groupId == '2' && optionId == '9'),
                isOptionInStock: (groupId, optionId) =>
                    !(groupId == '2' && optionId == '8'),
                onSelect: (_, optionId) {
                  tappedOptionId = optionId;
                },
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      // Tapping out-of-stock 'L' must not trigger onOptionSelected
      await tester.tap(find.text('L'));
      await tester.pump();
      expect(tappedOptionId, isNull);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'ProductSpecificationsCard renders HTML rich text, lists, and tables at 320px RTL without overflow',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 780));
      const htmlDescription = '''
      <h2>مواصفات الساعة</h2>
      <p>ساعة <strong>فاخرة</strong> <span style="color: #FF0000">مقاومة للماء</span>.</p>
      <ul>
        <li>الهيكل: ستانلس ستيل</li>
        <li>الضمان: سنتان</li>
      </ul>
      <table>
        <tr><th>الخاصية</th><th>القيمة</th></tr>
        <tr><td>القطر</td><td>38 مم</td></tr>
      </table>
    ''';

      await tester.pumpWidget(
        const MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: SingleChildScrollView(
                child: ProductSpecificationsCard(description: htmlDescription),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(Table), findsNothing);
      await tester.tap(find.byIcon(Icons.keyboard_arrow_down_rounded));
      await tester.pumpAndSettle();
      expect(find.byType(Table), findsOneWidget);
      expect(find.text('مواصفات الساعة', findRichText: true), findsOneWidget);
      expect(find.textContaining('فاخرة', findRichText: true), findsOneWidget);
      expect(
        find.textContaining('الهيكل: ستانلس ستيل', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('القطر', findRichText: true), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Verify technical citation artifacts like [cite:58] are stripped for customers
      await tester.pumpWidget(
        const MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: ProductSpecificationsCard(
                description:
                    'الخامة: قطن صافي [cite:58]\n• قصة مريحة [cite: 1, 2]',
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.textContaining('[cite'), findsNothing);
      expect(find.text('الخامة'), findsOneWidget);
      expect(find.text('قطن صافي'), findsOneWidget);
      expect(find.text('قصة مريحة'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.binding.setSurfaceSize(null);
    },
  );

  test('Fixed discount subtracts exact amount and formats badge as currency instead of percent', () {
    final fixedJeans = HomeProductItem.fromMap({
      'id': 53,
      'name': 'بنطال جينز رجالي أسود بقصة ضيقة وخمسة جيوب',
      'price': 16500,
      'discount_type': 'fixed',
      'discount_value': 1500,
      'discount_percent': 9,
      'imageUrl': '',
    });

    expect(fixedJeans.isFixedDiscount, isTrue);
    expect(fixedJeans.hasDiscount, isTrue);
    expect(fixedJeans.salePrice, 15000);
    expect(fixedJeans.discountBadgeText, '-1,500 ر.ي');

    final detailsState = ProductDetailsState(product: fixedJeans);
    expect(detailsState.hasDiscount, isTrue);
    expect(detailsState.unitPrice, 15000);
    expect(detailsState.discountBadgeText, '-1,500 ر.ي');

    final percentProduct = HomeProductItem.fromMap({
      'id': 89,
      'name': 'ساعة نسائية',
      'price': 70000,
      'discount_type': 'percent',
      'discount_value': 10,
      'discount_percent': 10,
      'imageUrl': '',
    });

    expect(percentProduct.isFixedDiscount, isFalse);
    expect(percentProduct.salePrice, 63000);
    expect(percentProduct.discountBadgeText, '-10%');
  });

  testWidgets(
    'Out-of-stock product shows red status and blocks Add to Cart in Wishlist and ProductDetails',
    (tester) async {
      final outOfStockWatch = HomeProductItem.fromMap({
        'id': 88,
        'name': 'ساعة رجالية كلاسيكية بميناء فاخر وسوار جلد طبيعي',
        'price': 98000,
        'stock_qty': 0,
        'stockText': 'غير متوفر',
        'imageUrl': '',
      });

      expect(outOfStockWatch.isOutOfStock, isTrue);
      expect(
        ProductDetailsState(product: outOfStockWatch).isOutOfStock,
        isTrue,
      );

      bool addTapped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: Column(
                children: [
                  const ProductDetailsHeaderInfo(
                    title: 'ساعة رجالية كلاسيكية',
                    description: '',
                    priceText: '98,000 ر.ي',
                    infoText: 'غير متوفر',
                    titleSize: 16,
                    priceSize: 18,
                    descSize: 12,
                    rowGap: 8,
                    isWide: false,
                  ),
                  WishlistItemTile(
                    item: outOfStockWatch,
                    onTap: () {},
                    onRemove: () {},
                    onAddToCart: () => addTapped = true,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('غير متوفر'), findsNWidgets(3));
      expect(find.text('متوفر في المخزون'), findsNothing);

      await tester.tap(find.byType(WishlistItemTile));
      // Tapping the disabled 'غير متوفر' button inside WishlistItemTile must not trigger onAddToCart
      await tester.tap(find.text('غير متوفر').last);
      await tester.pump();
      expect(addTapped, isFalse);
      expect(tester.takeException(), isNull);
    },
  );
}

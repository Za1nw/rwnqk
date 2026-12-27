import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/core/widgets/app_network_image.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/product_attribute_group.dart';
import 'package:rwnaqk_frontend/modules/catalog/models/product_details_state.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/product_attribute_selector.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_product_item.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Color options show color circle only without inline label text, and image options show image swatch only',
    (tester) async {
      const colorGroup = ProductAttributeGroup(
        id: 'color',
        name: 'اللون',
        type: ProductAttributeType.color,
        options: [
          ProductAttributeOption(id: 'blk', label: 'Black', value: '#000000'),
          ProductAttributeOption(id: 'wht', label: 'White', value: '#FFFFFF'),
        ],
      );
      const imageGroup = ProductAttributeGroup(
        id: 'style',
        name: 'الشكل',
        type: ProductAttributeType.image,
        options: [
          ProductAttributeOption(
            id: 's1',
            label: 'Classic',
            imageUrl: 'https://example.com/classic.jpg',
          ),
          ProductAttributeOption(
            id: 's2',
            label: 'Sport',
            imageUrl: 'https://example.com/sport.jpg',
          ),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: ProductAttributeSelector(
                groups: const [colorGroup, imageGroup],
                selectedAttributes: const {'color': 'blk', 'style': 's1'},
                onSelect: (_, _) {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      // Unselected option labels must NOT appear as visible Text inside swatches.
      expect(find.text('White'), findsNothing);
      expect(find.text('Sport'), findsNothing);

      // Selected names only appear in the header next to the group title (': Black', ': Classic'), not inside chips.
      expect(find.text('Black'), findsNothing);
      expect(find.text('Classic'), findsNothing);

      final imgs = tester.widgetList<AppNetworkImage>(
        find.byType(AppNetworkImage),
      );
      expect(imgs.length, 2);
      for (final img in imgs) {
        expect(img.fit, BoxFit.contain);
      }
      expect(tester.takeException(), isNull);
    },
  );

  test('ProductDetailsState.images prioritizes selected image attribute over color and base images', () {
    const product = HomeProductItem(
      id: 'p1',
      title: 'ساعة',
      description: '',
      brand: 'Brand',
      imageUrl: 'https://example.com/base-1.jpg',
      images: [
        'https://example.com/base-1.jpg',
        'https://example.com/base-2.jpg',
      ],
      price: 100,
      hasVariation: true,
    );
    const colorGroup = ProductAttributeGroup(
      id: '1',
      name: 'اللون',
      type: ProductAttributeType.color,
      options: [
        ProductAttributeOption(
          id: 'c1',
          label: 'أسود',
          value: '#000000',
          imageUrl: 'https://example.com/color-black.jpg',
        ),
      ],
    );
    const imageGroup = ProductAttributeGroup(
      id: '2',
      name: 'الموديل',
      type: ProductAttributeType.image,
      options: [
        ProductAttributeOption(
          id: 'i1',
          label: 'A',
          imageUrl: 'https://example.com/style-a.jpg',
        ),
        ProductAttributeOption(
          id: 'i2',
          label: 'B',
          imageUrl: 'https://example.com/style-b.jpg',
        ),
      ],
    );

    final state = ProductDetailsState(
      product: product,
      attributeGroups: const [colorGroup, imageGroup],
      selectedAttributes: const {'1': 'c1', '2': 'i2'},
    );

    expect(state.images.first, 'https://example.com/style-b.jpg');
    expect(state.images[1], 'https://example.com/color-black.jpg');
    expect(state.images[2], 'https://example.com/base-1.jpg');
  });
}

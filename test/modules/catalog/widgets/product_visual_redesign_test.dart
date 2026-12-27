import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/product_attribute_group.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/product_attribute_selector.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/product_details_header_card.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/product_purchase_bar.dart';

void main() {
  const sizes = ProductAttributeGroup(
    id: 'size',
    name: 'Size',
    type: ProductAttributeType.text,
    options: [
      ProductAttributeOption(id: 's', label: 'S'),
      ProductAttributeOption(id: 'm', label: 'M'),
      ProductAttributeOption(
        id: 'l',
        label: 'مقاس طويل جدًا مناسب للاختبار على شاشة صغيرة',
      ),
    ],
  );

  for (final direction in TextDirection.values) {
    for (final brightness in Brightness.values) {
      testWidgets(
        '320px $direction $brightness: compact options, long title and scaled price',
        (tester) async {
          tester.view.physicalSize = const Size(320, 900);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          await tester.pumpWidget(
            MaterialApp(
              theme: ThemeData(brightness: brightness),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: const TextScaler.linear(2)),
                child: Directionality(textDirection: direction, child: child!),
              ),
              home: Scaffold(
                bottomNavigationBar: ProductPurchaseBar(
                  totalPriceText: '999,999,999 ر.ي',
                  onAdd: () {},
                  onBuy: () {},
                ),
                body: SingleChildScrollView(
                  child: ProductDetailsHeaderCard(
                    images: const [],
                    title: 'عنوان منتج طويل جدًا يظهر كاملًا دون حذف تفاصيله المهمة',
                    description: '',
                    priceText: '999,999 ر.ي',
                    hasVariations: true,
                    attributeGroups: const [sizes],
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          final title = tester.widget<Text>(
            find.text(
              'عنوان منتج طويل جدًا يظهر كاملًا دون حذف تفاصيله المهمة',
            ),
          );
          expect(title.maxLines, isNull);
          expect(
            tester.getTopLeft(find.text('S')).dy,
            tester.getTopLeft(find.text('M')).dy,
          );
          expect(
            tester
                .getSize(
                  find
                      .ancestor(
                        of: find.text('S'),
                        matching: find.byType(InkWell),
                      )
                      .first,
                )
                .width,
            lessThan(100),
          );
        },
      );
    }
  }

  testWidgets(
    'Purchase actions preserve callbacks and disable when out of stock',
    (tester) async {
      var adds = 0;
      var buys = 0;
      Widget app(bool unavailable) => MaterialApp(
        home: Scaffold(
          bottomNavigationBar: ProductPurchaseBar(
            totalPriceText: '24,900 ر.ي',
            isOutOfStock: unavailable,
            onAdd: () => adds++,
            onBuy: () => buys++,
          ),
        ),
      );
      await tester.pumpWidget(app(false));
      await tester.tap(find.byType(FilledButton));
      await tester.tap(find.byType(TextButton));
      expect(adds, 1);
      expect(buys, 1);
      await tester.pumpWidget(app(true));
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
      expect(
        tester.widget<TextButton>(find.byType(TextButton)).onPressed,
        isNull,
      );
    },
  );

  testWidgets(
    'Color swatches retain accessible names and selection callbacks',
    (tester) async {
      String? selected;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ProductAttributeSelector(
              groups: const [
                ProductAttributeGroup(
                  id: 'color',
                  name: 'Color',
                  type: ProductAttributeType.color,
                  options: [
                    ProductAttributeOption(
                      id: 'red',
                      label: 'أحمر',
                      value: '#ff0000',
                    ),
                  ],
                ),
              ],
              selectedAttributes: const {},
              onSelect: (_, value) => selected = value,
            ),
          ),
        ),
      );
      await tester.tap(find.byTooltip('أحمر'));
      expect(selected, 'red');
    },
  );
}

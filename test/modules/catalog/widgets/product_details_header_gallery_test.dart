import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/core/widgets/app_network_image.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/product_details_header_gallery.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Widget wrap(Widget child) {
    return MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(14),
            child: child,
          ),
        ),
      ),
    );
  }

  testWidgets(
    'ProductDetailsHeaderGallery uses BoxFit.contain (no cropping) with 1:1 AspectRatio and renders thumbnails without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      const urls = [
        'https://example.com/product-1.jpg',
        'https://example.com/product-2.jpg',
        'https://example.com/product-3.jpg',
      ];

      await tester.pumpWidget(
        wrap(
          ProductDetailsHeaderGallery(
            images: urls,
            radius: 16,
            isFavorite: false,
            onFavorite: () {},
            discountText: '-20%',
          ),
        ),
      );
      await tester.pump();

      final aspect = tester.widget<AspectRatio>(find.byType(AspectRatio).first);
      expect(aspect.aspectRatio, 1.0);

      final images = tester.widgetList<AppNetworkImage>(
        find.byType(AppNetworkImage),
      );
      expect(images, isNotEmpty);
      for (final img in images) {
        expect(img.fit, BoxFit.contain);
      }

      expect(find.text('1/3'), findsOneWidget);
      expect(find.text('-20%'), findsOneWidget);
      expect(find.byIcon(Icons.open_in_full_rounded), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'ProductDetailsHeaderGallery opens fullscreen viewer on zoom button tap and displays controls',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      const urls = [
        'https://example.com/product-1.jpg',
        'https://example.com/product-2.jpg',
      ];

      await tester.pumpWidget(
        wrap(
          ProductDetailsHeaderGallery(
            images: urls,
            radius: 16,
            isFavorite: false,
            onFavorite: null,
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.byIcon(Icons.open_in_full_rounded));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.text('1 / 2'), findsOneWidget);
      expect(find.byIcon(Icons.zoom_in_rounded), findsOneWidget);
      expect(find.byIcon(Icons.close_rounded), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('1 / 2'), findsNothing);
    },
  );
}

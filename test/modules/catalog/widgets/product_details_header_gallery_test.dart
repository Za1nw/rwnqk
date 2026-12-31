import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/core/widgets/app_network_image.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/product_details_header_gallery.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Widget wrap(
    Widget child, {
    Brightness brightness = Brightness.light,
    TextDirection direction = TextDirection.rtl,
  }) {
    return MaterialApp(
      theme: ThemeData(brightness: brightness),
      home: Directionality(
        textDirection: direction,
        child: Scaffold(body: SingleChildScrollView(child: child)),
      ),
    );
  }

  testWidgets('Single image hides vertical thumbnails and pagination dots', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      wrap(
        const ProductDetailsHeaderGallery(
          images: ['https://example.com/single.jpg'],
          radius: 16,
          isFavorite: false,
          onFavorite: null,
          useWaveBottom: true,
        ),
      ),
    );
    await tester.pump();

    expect(find.byKey(const ValueKey('gallery_thumbnail_strip')), findsNothing);
    expect(find.byKey(const ValueKey('gallery_pagination_dots')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Multiple images use adaptive 1:1 starting ratio with BoxFit.cover foreground, vertical thumbnails, and image counter',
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
            useWaveBottom: true,
            discountText: 'خصم 15%',
          ),
        ),
      );
      await tester.pump();

      final aspect = tester.widget<AspectRatio>(find.byType(AspectRatio).first);
      expect(aspect.aspectRatio, closeTo(3 / 4, 0.001));

      // Full-bleed gallery image inside Hero uses BoxFit.cover to fill the entire space
      final foregroundImage = tester.widget<AppNetworkImage>(
        find.descendant(
          of: find.byType(Hero),
          matching: find.byType(AppNetworkImage),
        ),
      );
      expect(foregroundImage.fit, BoxFit.cover);

      expect(
        find.byKey(const ValueKey('gallery_thumbnail_strip')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('gallery_pagination_dots')),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Updating selectedIndex from color/variant selection runs smoothly',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      const urls = [
        'https://example.com/red.jpg',
        'https://example.com/blue.jpg',
        'https://example.com/green.jpg',
      ];

      await tester.pumpWidget(
        wrap(
          const ProductDetailsHeaderGallery(
            images: urls,
            selectedIndex: 0,
            radius: 16,
            isFavorite: false,
            onFavorite: null,
            useWaveBottom: true,
          ),
        ),
      );
      await tester.pump();

      await tester.pumpWidget(
        wrap(
          const ProductDetailsHeaderGallery(
            images: urls,
            selectedIndex: 2,
            radius: 16,
            isFavorite: false,
            onFavorite: null,
            useWaveBottom: true,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 350));

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Tapping main image opens fullscreen viewer with controls and closes cleanly',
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
          const ProductDetailsHeaderGallery(
            images: urls,
            radius: 16,
            isFavorite: false,
            onFavorite: null,
            useWaveBottom: true,
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.byType(PageView));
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

  testWidgets('Large gallery (>6 images) hides +N badge and dots cleanly', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final urls = List.generate(
      8,
      (i) => 'https://example.com/product-${i + 1}.jpg',
    );

    await tester.pumpWidget(
      wrap(
        ProductDetailsHeaderGallery(
          images: urls,
          radius: 16,
          isFavorite: false,
          onFavorite: null,
          useWaveBottom: true,
        ),
      ),
    );
    await tester.pump();

    expect(
      find.byKey(const ValueKey('gallery_more_images_badge')),
      findsNothing,
    );
    expect(find.text('+4'), findsNothing);
    expect(find.byKey(const ValueKey('gallery_pagination_dots')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Empty images list renders placeholder cleanly without overflow',
    (tester) async {
      await tester.pumpWidget(
        wrap(
          const ProductDetailsHeaderGallery(
            images: [],
            radius: 16,
            isFavorite: false,
            onFavorite: null,
            useWaveBottom: true,
          ),
          brightness: Brightness.dark,
        ),
      );
      await tester.pump();

      expect(find.byIcon(Icons.image_outlined), findsOneWidget);
      expect(
        find.byKey(const ValueKey('gallery_thumbnail_strip')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('gallery_pagination_dots')),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    },
  );
}

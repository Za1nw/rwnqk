import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lottie/lottie.dart';
import 'package:rwnaqk_frontend/core/widgets/app_startup.dart';
import 'package:rwnaqk_frontend/core/widgets/brand_splash.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const readyApp = MaterialApp(home: Scaffold(body: Text('Ready')));

  testWidgets('splash stays light when the system and ready app are dark', (
    tester,
  ) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    final completion = Completer<Widget>();
    await tester.pumpWidget(AppStartup(initialize: () => completion.future));

    expect(
      Theme.of(tester.element(find.byType(BrandSplash))).brightness,
      Brightness.light,
    );
    expect(
      tester.widget<LottieBuilder>(find.byType(LottieBuilder)).delegates,
      isNull,
    );

    completion.complete(
      MaterialApp(
        theme: ThemeData.dark(),
        home: const Scaffold(body: Text('Dark app')),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      Theme.of(tester.element(find.text('Dark app'))).brightness,
      Brightness.dark,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('dark splash resolves and renders its animation colors', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: const BrandSplash(isLoading: false),
      ),
    );
    final builder = tester.widget<LottieBuilder>(find.byType(LottieBuilder));
    final composition = await AssetLottie('assets/ronaq_splash_lottie.json')
        .load();
    // Resolving delegates must also work for the actual bundled shape names.
    expect(
      () => LottieDrawable(composition, delegates: builder.delegates),
      returnsNormally,
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  test(
    'bundled splash Lottie decodes with its expected dimensions and duration',
    () async {
      final composition = await AssetLottie('assets/ronaq_splash_lottie.json')
          .load();
      expect(composition.bounds.width, 1000);
      expect(composition.bounds.height, 500);
      expect(composition.duration.inMilliseconds, closeTo(3600, 40));
      expect(composition.layers, isNotEmpty);
    },
  );

  testWidgets('reduced motion renders a static brand on a small screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      const MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(
            disableAnimations: true,
            textScaler: TextScaler.linear(2),
          ),
          child: BrandSplash(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(tester.binding.hasScheduledFrame, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'shows splash until initialization finishes and starts only once',
    (tester) async {
      final completion = Completer<Widget>();
      var calls = 0;
      var readyCalls = 0;
      final startup = AppStartup(
        initialize: () {
          calls++;
          return completion.future;
        },
        onReady: () => readyCalls++,
      );
      await tester.pumpWidget(startup);
      expect(find.byType(LottieBuilder), findsOneWidget);
      expect(find.textContaining('تجهيز'), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('Ready'), findsNothing);
      await tester.pumpWidget(startup);
      expect(calls, 1);
      expect(readyCalls, 0);

      completion.complete(readyApp);
      await tester.pumpAndSettle();
      expect(find.text('Ready'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(readyCalls, 1);
    },
  );

  testWidgets(
    'waits for splash animation to finish when initialization completes early',
    (tester) async {
      final completion = Completer<Widget>();
      var readyCalls = 0;
      await tester.pumpWidget(
        AppStartup(
          initialize: () => completion.future,
          onReady: () => readyCalls++,
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      completion.complete(readyApp);
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Ready'), findsNothing);
      expect(find.byType(LottieBuilder), findsOneWidget);
      expect(readyCalls, 0);

      await tester.pumpAndSettle();
      expect(find.text('Ready'), findsOneWidget);
      expect(readyCalls, 1);
    },
  );

  testWidgets(
    'shows bottom sweeping bar if animation finishes while still initializing',
    (tester) async {
      final completion = Completer<Widget>();
      var readyCalls = 0;
      await tester.pumpWidget(
        AppStartup(
          initialize: () => completion.future,
          onReady: () => readyCalls++,
        ),
      );

      // Let AssetLottie finish loading and anchor frame 0.
      await tester.pump(const Duration(milliseconds: 100));
      // Advance in 100ms frames past the 3600ms Lottie duration while loading.
      for (var i = 0; i < 38; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pump();
      expect(find.text('Ready'), findsNothing);
      expect(find.byType(LottieBuilder), findsOneWidget);
      expect(find.byKey(const ValueKey('splash_loading_bar')), findsOneWidget);
      expect(find.byType(PositionedDirectional), findsOneWidget);
      expect(readyCalls, 0);

      completion.complete(readyApp);
      await tester.pumpAndSettle();
      expect(find.text('Ready'), findsOneWidget);
      expect(readyCalls, 1);
    },
  );

  testWidgets(
    'startup frame hitch does not skip the beginning of the splash animation',
    (tester) async {
      final completion = Completer<Widget>();
      await tester.pumpWidget(AppStartup(initialize: () => completion.future));
      // Load composition & anchor tick 0 at 0.0.
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump();
      // Simulate a 1500ms main-thread hitch (e.g. Firebase/plugin init).
      await tester.pump(const Duration(milliseconds: 1500));

      final lottie = tester.widget<LottieBuilder>(find.byType(LottieBuilder));
      expect(lottie.controller!.value, lessThan(0.05));

      completion.complete(readyApp);
      await tester.pumpAndSettle();
      expect(find.text('Ready'), findsOneWidget);
    },
  );

  testWidgets('failure stays on splash and retry can recover', (tester) async {
    var calls = 0;
    var readyCalls = 0;
    final retry = Completer<Widget>();
    await tester.pumpWidget(
      AppStartup(
        initialize: () async {
          calls++;
          if (calls == 1) throw StateError('private diagnostic');
          return retry.future;
        },
        onReady: () => readyCalls++,
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isA<StateError>());
    await tester.pumpAndSettle();
    expect(find.text('إعادة المحاولة'), findsOneWidget);
    expect(find.textContaining('private diagnostic'), findsNothing);
    expect(readyCalls, 0);

    await tester.tap(find.text('إعادة المحاولة'));
    await tester.pump();
    expect(calls, 2);
    expect(find.byType(FilledButton), findsNothing);
    retry.complete(readyApp);
    await tester.pumpAndSettle();
    expect(find.text('Ready'), findsOneWidget);
    expect(readyCalls, 1);
  });

  testWidgets('completion after removal does not update disposed state', (
    tester,
  ) async {
    final completion = Completer<Widget>();
    var readyCalls = 0;
    await tester.pumpWidget(
      AppStartup(
        initialize: () => completion.future,
        onReady: () => readyCalls++,
      ),
    );
    await tester.pumpWidget(const SizedBox());
    completion.complete(readyApp);
    await tester.pump();
    expect(readyCalls, 0);
    expect(tester.takeException(), isNull);
  });
}

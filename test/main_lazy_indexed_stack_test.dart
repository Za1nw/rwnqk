import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/modules/cart/views/cart_view.dart';
import 'package:rwnaqk_frontend/modules/home/providers/home_providers.dart';
import 'package:rwnaqk_frontend/modules/home/views/home_view.dart';
import 'package:rwnaqk_frontend/modules/home/views/main_view.dart';
import 'package:rwnaqk_frontend/modules/orders/providers/orders_providers.dart';
import 'package:rwnaqk_frontend/modules/orders/views/orders_view.dart';

class TestHomeContentNotifier extends HomeContentNotifier {
  @override
  HomeContentState build() {
    return const HomeContentState(
      banners: [],
      categories: [],
      flashSale: [],
      newItems: [],
      isLoading: false,
      hasLoaded: true,
    );
  }
}

class FakeOrdersNotifier extends OrdersNotifier {
  @override
  OrdersState build() => const OrdersState();
  @override
  Future<void> loadOrders({bool refresh = false}) async {}
}

void main() {
  testWidgets('MainScreen lazily mounts tabs only when navigated to', (tester) async {
    final container = ProviderContainer(
      overrides: [
        homeContentProvider.overrideWith(TestHomeContentNotifier.new),
        ordersProvider.overrideWith(FakeOrdersNotifier.new),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: MainScreen(),
        ),
      ),
    );

    // Initial render: index 0 (HomeScreen) is rendered
    expect(find.byType(HomeScreen), findsOneWidget);

    // OrdersScreen and CartScreen MUST NOT be built in the widget tree on startup!
    expect(find.byType(OrdersScreen), findsNothing);
    expect(find.byType(CartScreen), findsNothing);

    // Navigate to Tab 2 (Orders)
    container.read(mainNavigationProvider.notifier).state = 2;
    await tester.pump(const Duration(milliseconds: 50));

    // Now OrdersScreen is mounted
    expect(find.byType(OrdersScreen), findsOneWidget);
    expect(find.byType(CartScreen), findsNothing);

    // Navigate to Tab 3 (Cart)
    container.read(mainNavigationProvider.notifier).state = 3;
    await tester.pump(const Duration(milliseconds: 50));

    // Now both OrdersScreen and CartScreen exist in the tree (OrdersScreen is offstage in IndexedStack)
    expect(find.byType(OrdersScreen, skipOffstage: false), findsOneWidget);
    expect(find.byType(CartScreen), findsOneWidget);

    // Unmount widget cleanly before disposing
    await tester.pumpWidget(const SizedBox());
  });
}

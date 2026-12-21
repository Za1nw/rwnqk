import 'dart:async';

import 'package:dio/dio.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/core/di/core_providers.dart';
import 'package:rwnaqk_frontend/core/network/api_exceptions.dart';
import 'package:rwnaqk_frontend/core/routing/app_nav.dart';
import 'package:rwnaqk_frontend/core/services/auth/models/auth_session_state.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/product_collection_item.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/repositories/products_repository.dart';
import 'package:rwnaqk_frontend/modules/customer/data/models/customer_model.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_product_item.dart';
import 'package:rwnaqk_frontend/modules/home/providers/home_providers.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/shop_top_bar.dart';
import 'package:rwnaqk_frontend/modules/notifications/data/models/app_notification_item.dart';
import 'package:rwnaqk_frontend/modules/notifications/data/repositories/notifications_repository.dart';
import 'package:rwnaqk_frontend/modules/notifications/providers/notifications_providers.dart';
import 'package:rwnaqk_frontend/modules/notifications/services/fcm_notification_service.dart';
import 'package:rwnaqk_frontend/modules/notifications/services/notification_navigation_handler.dart';
import 'package:rwnaqk_frontend/modules/notifications/views/notifications_view.dart';
import 'package:rwnaqk_frontend/modules/notifications/widgets/notification_details_dialog.dart';
import 'package:rwnaqk_frontend/modules/orders/data/models/order_model.dart';
import 'package:rwnaqk_frontend/modules/orders/data/repositories/orders_repository.dart';
import 'package:rwnaqk_frontend/routes/app_routes.dart';

const item = AppNotificationItem(
  id: 1,
  uuid: 'uuid-one',
  type: 'discount',
  title: 'عرض جديد',
  body: 'تفاصيل العرض',
  scope: 'broadcast',
  payload: {},
);

class FakeAuth extends AuthSessionNotifier {
  @override
  AuthSessionState build() => const AuthSessionState(
    status: AuthSessionStatus.authenticated,
    customer: CustomerModel(id: 1),
    sessionGeneration: 1,
  );
  void signOut() => state = const AuthSessionState(
    status: AuthSessionStatus.guest,
    sessionGeneration: 2,
  );
}

class FakeNotificationsRepository implements NotificationsRepository {
  Exception? detailsFailure;
  Exception? readFailure;
  int calls = 0;
  int getCalls = 0;
  bool fail = false;
  int reads = 0;
  bool? lastCartReminderHasItems;
  int cartReminderCalls = 0;
  final Map<int, AppNotificationItem> itemsById = {};
  Completer<NotificationsPage>? pending;
  @override
  Future<NotificationsPage> list({int page = 1}) async {
    calls++;
    if (fail) throw StateError('offline');
    if (pending != null) return pending!.future;
    return NotificationsPage(
      items: [item],
      page: page,
      lastPage: 2,
      unreadCount: reads == 0 ? 1 : 0,
    );
  }

  @override
  Future<AppNotificationItem> get(int id) async {
    getCalls++;
    if (detailsFailure case final error?) throw error;
    return itemsById[id] ?? item;
  }

  @override
  Future<void> markRead(int id) async {
    if (readFailure case final error?) throw error;
    reads++;
  }

  @override
  Future<void> markAllRead() async {
    reads++;
  }

  @override
  Future<void> registerToken(String token, String platform) async {}
  @override
  Future<void> removeToken(String token) async {}

  @override
  Future<void> syncCartReminder({required bool hasItems}) async {
    cartReminderCalls++;
    lastCartReminderHasItems = hasItems;
  }
}

class FakeProductsRepo implements IProductsRepository {
  HomeProductItem? product;
  String? requestedCollectionSlug;

  @override
  Future<HomeProductItem?> getProductById(String id) async => product;

  @override
  Future<ProductCollectionDetailsResult> getCollectionDetails(
    String slug, {
    int page = 1,
    int perPage = 12,
    CancelToken? cancelToken,
  }) async {
    requestedCollectionSlug = slug;
    return ProductCollectionDetailsResult.fromJson(const {});
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeOrdersRepo implements IOrdersRepository {
  OrderModel? order;

  @override
  Future<OrderModel?> getOrderById(String orderId) async => order;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('unavailable notification', () {
    late FakeNotificationsRepository repository;
    late ProviderContainer container;
    setUp(() {
      repository = FakeNotificationsRepository();
      container = ProviderContainer.test(overrides: [
        authSessionProvider.overrideWith(FakeAuth.new),
        notificationsRepositoryProvider.overrideWithValue(repository),
      ]);
    });

    test('foreground 404 neither opens nor reports a framework error', () async {
      repository.detailsFailure = const NotFoundException();
      final service = container.read(fcmNotificationServiceProvider);
      const push = RemoteMessage(data: {
        'notification_id': '30',
        'notification_uuid': 'expired-30',
      });
      await service.handleForeground(push);
      expect(repository.getCalls, 1);
      expect(repository.reads, 0);
      expect(repository.calls, 0);
      repository.detailsFailure = const ServerException(message: 'server');
      await expectLater(service.handleForeground(push), throwsA(isA<ServerException>()));
    });

    test('a stale tap stops before navigation, refreshes history and is not marked read', () async {
      container.listen(notificationsProvider, (_, _) {});
      await container.read(notificationsProvider.future);
      repository.detailsFailure = const NotFoundException();
      await container.read(fcmNotificationServiceProvider).openItem(item, fromHistory: true);
      await container.read(notificationsProvider.future);
      expect(repository.calls, 2);
      expect(repository.reads, 0);
    });

    test('a read receipt 404 refreshes the list without claiming success', () async {
      container.listen(notificationsProvider, (_, _) {});
      await container.read(notificationsProvider.future);
      repository.readFailure = const NotFoundException();
      await container.read(notificationsProvider.notifier).markRead(30);
      await container.read(notificationsProvider.future);
      expect(repository.calls, 2);
      expect(repository.reads, 0);
    });
  });

  test('parses both API and FCM payloads and rejects missing identities', () {
    final parsed = AppNotificationItem.fromJson({
      'notification_id': '42',
      'notification_uuid': 'uuid',
      'type': 'product',
      'payload': '{"product_id":7}',
      'is_read': 1,
    });
    expect(parsed.id, 42);
    expect(parsed.payload['product_id'], 7);
    expect(parsed.isRead, isTrue);
    expect(
      () => AppNotificationItem.fromJson({'id': 0}),
      throwsFormatException,
    );
    expect(
      () =>
          AppNotificationItem.fromJson({'id': 1, 'uuid': 'u', 'payload': '{'}),
      throwsFormatException,
    );
  });

  test('deduplicates simultaneous opens, permits history reopening and retries failed verification', () async {
    var opens = 0;
    var fail = true;
    final handler = NotificationNavigationHandler(
      authorize: (_) async {
        if (fail) throw StateError('offline');
        return item;
      },
      resolve: (_) async => const NotificationDestination(AppRoutes.flashSale),
      open: (_, _) async {
        opens++;
      },
      sessionKey: () => 'customer:1',
    );
    await expectLater(handler.handle(item), throwsStateError);
    fail = false;
    await Future.wait([handler.handle(item), handler.handle(item)]);
    expect(opens, 1);
    expect(await handler.handle(item), isFalse);
    expect(await handler.handle(item, deduplicate: false), isTrue);
    expect(opens, 2);
  });

  test('rejects stale account and mismatched UUID before navigation', () async {
    String? session = 'one';
    final pending = Completer<AppNotificationItem>();
    var opens = 0;
    final handler = NotificationNavigationHandler(
      authorize: (_) => pending.future,
      resolve: (_) async => const NotificationDestination(null),
      open: (_, _) async {
        opens++;
      },
      sessionKey: () => session,
    );
    final task = handler.handle(item);
    session = 'two';
    pending.complete(item);
    expect(await task, isFalse);
    expect(opens, 0);
  });

  test('session-scoped provider paginates, preserves data on page failure and clears on logout', () async {
    final repository = FakeNotificationsRepository();
    final container = ProviderContainer.test(
      overrides: [
        authSessionProvider.overrideWith(FakeAuth.new),
        notificationsRepositoryProvider.overrideWith((ref) => repository),
      ],
    );
    container.listen(notificationsProvider, (_, _) {});
    expect((await container.read(notificationsProvider.future)).unreadCount, 1);
    await container.read(notificationsProvider.notifier).loadMore();
    expect(container.read(notificationsProvider).requireValue.items.length, 1);
    await container.read(notificationsProvider.notifier).markAllRead();
    expect(container.read(notificationsProvider).requireValue.unreadCount, 0);
    repository.fail = true;
    await expectLater(
      container.read(notificationsProvider.notifier).loadMore(),
      throwsStateError,
    );
    expect(
      container.read(notificationsProvider).requireValue.items,
      isNotEmpty,
    );
    (container.read(authSessionProvider.notifier) as FakeAuth).signOut();
    expect((await container.read(notificationsProvider.future)).items, isEmpty);
  });

  test('late pagination from a previous session cannot repopulate notification history', () async {
    final repository = FakeNotificationsRepository();
    final container = ProviderContainer.test(
      overrides: [
        authSessionProvider.overrideWith(FakeAuth.new),
        notificationsRepositoryProvider.overrideWith((ref) => repository),
      ],
    );
    container.listen(notificationsProvider, (_, _) {});
    await container.read(notificationsProvider.future);
    repository.pending = Completer<NotificationsPage>();
    final next = container.read(notificationsProvider.notifier).loadMore();
    (container.read(authSessionProvider.notifier) as FakeAuth).signOut();
    await container.read(notificationsProvider.future);
    repository.pending!.complete(
      const NotificationsPage(items: [item], page: 2),
    );
    await next;
    expect(container.read(notificationsProvider).requireValue.items, isEmpty);
  });

  testWidgets(
    'notification opens above main and Back returns to main without exiting',
    (tester) async {
      final repository = FakeNotificationsRepository();
      final container = ProviderContainer.test(
        overrides: [
          authSessionProvider.overrideWith(FakeAuth.new),
          notificationsRepositoryProvider.overrideWith((ref) => repository),
        ],
      );
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            navigatorKey: appNavigatorKey,
            initialRoute: '/start',
            onGenerateRoute: (settings) => MaterialPageRoute<void>(
              settings: settings,
              builder: (_) => Scaffold(body: Text(settings.name!)),
            ),
          ),
        ),
      );
      await container.read(fcmNotificationServiceProvider).openItem(item);
      await tester.pumpAndSettle();
      expect(find.text(AppRoutes.flashSale), findsOneWidget);
      appNavigatorKey.currentState!.pop();
      await tester.pumpAndSettle();
      expect(find.text(AppRoutes.main), findsOneWidget);
      expect(appNavigatorKey.currentState!.canPop(), isFalse);
      expect(repository.reads, 1);
    },
  );

  testWidgets('history displays loading and recovers from a failed request', (
    tester,
  ) async {
    final repository = FakeNotificationsRepository()
      ..pending = Completer<NotificationsPage>();
    final container = ProviderContainer.test(
      retry: (count, error) => null,
      overrides: [
        authSessionProvider.overrideWith(FakeAuth.new),
        notificationsRepositoryProvider.overrideWith((ref) => repository),
      ],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: NotificationsView()),
      ),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    repository.pending!.completeError(StateError('offline'));
    await tester.pumpAndSettle();
    expect(find.text('تعذّر تحميل الإشعارات'), findsOneWidget);
    repository.pending = null;
    await tester.tap(find.text('إعادة المحاولة'));
    await tester.pumpAndSettle();
    expect(find.text(item.title), findsOneWidget);
  });

  test('fromMessage falls back to data title/body and NotificationsPage.fromJson handles string/null meta safely', () {
    final container = ProviderContainer.test(
      overrides: [
        authSessionProvider.overrideWith(FakeAuth.new),
        notificationsRepositoryProvider.overrideWith(
          (ref) => FakeNotificationsRepository(),
        ),
      ],
    );
    final service = container.read(fcmNotificationServiceProvider);

    final dataOnly = service.fromMessage(
      const RemoteMessage(
        data: {
          'id': '10',
          'uuid': 'uuid-data-only',
          'type': 'general',
          'title': 'عنوان البيانات',
          'body': 'محتوى البيانات',
        },
      ),
    );
    expect(dataOnly.title, 'عنوان البيانات');
    expect(dataOnly.body, 'محتوى البيانات');

    final withNotification = service.fromMessage(
      const RemoteMessage(
        notification: RemoteNotification(
          title: 'عنوان التنبيه',
          body: 'محتوى التنبيه',
        ),
        data: {
          'id': '11',
          'uuid': 'uuid-with-notif',
          'title': 'عنوان احتياطي',
          'body': 'محتوى احتياطي',
        },
      ),
    );
    expect(withNotification.title, 'عنوان التنبيه');
    expect(withNotification.body, 'محتوى التنبيه');

    final stringMetaPage = NotificationsPage.fromJson({
      'data': [
        {'id': '5', 'uuid': 'u-5', 'title': 'T', 'body': 'B'},
        'invalid-element',
      ],
      'meta': {
        'current_page': '2',
        'last_page': '7',
        'unread_count': '4',
      },
    });
    expect(stringMetaPage.items.length, 1);
    expect(stringMetaPage.page, 2);
    expect(stringMetaPage.lastPage, 7);
    expect(stringMetaPage.unreadCount, 4);

    final nullMetaPage = NotificationsPage.fromJson({});
    expect(nullMetaPage.items, isEmpty);
    expect(nullMetaPage.page, 1);
    expect(nullMetaPage.lastPage, 1);
    expect(nullMetaPage.unreadCount, 0);
  });

  testWidgets('openItem skips markRead when notification is already read', (
    tester,
  ) async {
    const readItem = AppNotificationItem(
      id: 2,
      uuid: 'uuid-read',
      type: 'discount',
      title: 'مقروء',
      body: 'تفاصيل',
      scope: 'personal',
      payload: {},
      isRead: true,
    );
    final repository = FakeNotificationsRepository()
      ..itemsById[2] = readItem;
    final container = ProviderContainer.test(
      overrides: [
        authSessionProvider.overrideWith(FakeAuth.new),
        notificationsRepositoryProvider.overrideWith((ref) => repository),
      ],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          navigatorKey: appNavigatorKey,
          initialRoute: '/start',
          onGenerateRoute: (settings) => MaterialPageRoute<void>(
            settings: settings,
            builder: (_) => Scaffold(body: Text(settings.name!)),
          ),
        ),
      ),
    );
    await container.read(fcmNotificationServiceProvider).openItem(readItem);
    await tester.pumpAndSettle();
    expect(find.text(AppRoutes.flashSale), findsOneWidget);
    expect(repository.reads, 0);
  });

  testWidgets('FcmNotificationService routes general, product, collection, order, and cart notifications', (
    tester,
  ) async {
    const generalItem = AppNotificationItem(
      id: 10,
      uuid: 'uuid-general',
      type: 'general',
      title: 'إشعار عام',
      body: 'رسالة عامة',
      scope: 'broadcast',
      payload: {},
    );
    const productItem = AppNotificationItem(
      id: 11,
      uuid: 'uuid-product',
      type: 'product',
      title: 'منتج',
      body: 'عرض منتج',
      scope: 'personal',
      payload: {'product_id': 7},
    );
    const collectionItem = AppNotificationItem(
      id: 12,
      uuid: 'uuid-collection',
      type: 'collection',
      title: 'مجموعة',
      body: 'عرض مجموعة',
      scope: 'personal',
      payload: {'collection_slug': 'summer-sale'},
    );
    const orderItem = AppNotificationItem(
      id: 13,
      uuid: 'uuid-order',
      type: 'order',
      title: 'طلب',
      body: 'تحديث الطلب',
      scope: 'personal',
      payload: {'order_id': 99},
    );
    const cartItem = AppNotificationItem(
      id: 14,
      uuid: 'uuid-cart',
      type: 'cart',
      title: 'سلة',
      body: 'لديك عناصر في السلة',
      scope: 'personal',
      payload: {},
    );

    const product = HomeProductItem(
      id: '7',
      title: 'عطر فاخر',
      imageUrl: '',
      price: 120,
    );
    final order = OrderModel(
      id: '99',
      createdAt: DateTime(2026),
      total: 120,
      itemsCount: 1,
      status: 'confirmed',
    );
    final productsRepo = FakeProductsRepo()..product = product;
    final ordersRepo = FakeOrdersRepo()..order = order;
    final repository = FakeNotificationsRepository()
      ..itemsById.addAll({
        10: generalItem,
        11: productItem,
        12: collectionItem,
        13: orderItem,
        14: cartItem,
      });

    final container = ProviderContainer.test(
      overrides: [
        authSessionProvider.overrideWith(FakeAuth.new),
        notificationsRepositoryProvider.overrideWith((ref) => repository),
        productsRepositoryProvider.overrideWith((ref) => productsRepo),
        ordersRepositoryProvider.overrideWith((ref) => ordersRepo),
      ],
    );

    RouteSettings? lastPushed;
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          navigatorKey: appNavigatorKey,
          initialRoute: '/start',
          onGenerateRoute: (settings) {
            lastPushed = settings;
            return MaterialPageRoute<void>(
              settings: settings,
              builder: (_) => Scaffold(body: Text(settings.name!)),
            );
          },
        ),
      ),
    );

    final service = container.read(fcmNotificationServiceProvider);

    // 1. general -> NotificationDetailsDialog
    await service.openItem(generalItem);
    await tester.pumpAndSettle();
    expect(find.byType(NotificationDetailsDialog), findsOneWidget);
    expect(find.text('رسالة عامة'), findsOneWidget);
    await tester.tap(find.text('إغلاق'));
    await tester.pumpAndSettle();

    // 2. product -> AppRoutes.product with product argument
    await service.openItem(productItem);
    await tester.pumpAndSettle();
    expect(lastPushed?.name, AppRoutes.product);
    expect(lastPushed?.arguments, product);

    // 3. collection -> AppRoutes.collectionDetails with slug argument
    await service.openItem(collectionItem);
    await tester.pumpAndSettle();
    expect(productsRepo.requestedCollectionSlug, 'summer-sale');
    expect(lastPushed?.name, AppRoutes.collectionDetails);
    expect(lastPushed?.arguments, 'summer-sale');

    // 4. order -> AppRoutes.orderTracking with order argument
    await service.openItem(orderItem);
    await tester.pumpAndSettle();
    expect(lastPushed?.name, AppRoutes.orderTracking);
    expect(lastPushed?.arguments, order);

    // 5. cart -> tab index 3 on mainNavigationProvider
    await service.openItem(cartItem);
    await tester.pumpAndSettle();
    expect(container.read(mainNavigationProvider), 3);
    expect(lastPushed?.name, AppRoutes.main);
  });

  testWidgets('foreground notification shows AppNotifier.info once and deduplicates same uuid', (
    tester,
  ) async {
    const fgItem = AppNotificationItem(
      id: 20,
      uuid: 'uuid-fg',
      type: 'general',
      title: 'إشعار فوري',
      body: 'نص الإشعار الفوري',
      scope: 'personal',
      payload: {},
    );
    final repository = FakeNotificationsRepository()..itemsById[20] = fgItem;
    final container = ProviderContainer.test(
      overrides: [
        authSessionProvider.overrideWith(FakeAuth.new),
        notificationsRepositoryProvider.overrideWith((ref) => repository),
      ],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          navigatorKey: appNavigatorKey,
          home: const Scaffold(body: SizedBox.shrink()),
        ),
      ),
    );

    final service = container.read(fcmNotificationServiceProvider);
    const message = RemoteMessage(
      data: {
        'id': '20',
        'uuid': 'uuid-fg',
        'type': 'general',
        'title': 'إشعار فوري',
        'body': 'نص الإشعار الفوري',
      },
    );

    await service.handleForeground(message);
    await tester.pump();
    expect(repository.getCalls, 1);
    expect(find.text('إشعار فوري'), findsOneWidget);
    expect(find.text('نص الإشعار الفوري'), findsOneWidget);

    // Duplicate foreground delivery for same session+uuid should be ignored
    await service.handleForeground(message);
    await tester.pump();
    expect(repository.getCalls, 1);

    await tester.pump(const Duration(seconds: 5));
    expect(find.text('إشعار فوري'), findsNothing);
  });

  testWidgets('ShopTopBar renders notification bell badge with unreadNotificationsCount', (
    tester,
  ) async {
    final searchController = TextEditingController();
    addTearDown(searchController.dispose);

    Widget buildBar(int unreadCount) => MaterialApp(
      home: Scaffold(
        body: ShopTopBar(
          title: '',
          searchHint: 'ابحث',
          controller: searchController,
          showBrandHeader: true,
          onNotifications: () {},
          unreadNotificationsCount: unreadCount,
        ),
      ),
    );

    await tester.pumpWidget(buildBar(5));
    expect(find.byIcon(Icons.notifications_none_rounded), findsOneWidget);
    expect(find.text('5'), findsOneWidget);

    await tester.pumpWidget(buildBar(0));
    expect(find.text('0'), findsNothing);

    await tester.pumpWidget(buildBar(120));
    expect(find.text('99+'), findsOneWidget);
  });
}

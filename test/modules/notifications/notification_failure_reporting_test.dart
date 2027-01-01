import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rwnaqk_frontend/core/di/core_providers.dart';
import 'package:rwnaqk_frontend/core/network/api_exceptions.dart';
import 'package:rwnaqk_frontend/modules/notifications/providers/notifications_providers.dart';
import 'package:rwnaqk_frontend/modules/notifications/services/fcm_notification_service.dart';

import 'notification_token_lifecycle_test.dart' show RecordingCrashlytics;
import 'notifications_test.dart' show FakeAuth, FakeNotificationsRepository;

class _FailingReminderRepository extends FakeNotificationsRepository {
  Object? failure;

  @override
  Future<void> syncCartReminder({required bool hasItems}) async {
    cartReminderCalls++;
    if (failure case final error?) throw error;
    lastCartReminderHasItems = hasItems;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late RecordingCrashlytics crashlytics;
  late _FailingReminderRepository repository;
  late FcmNotificationService service;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    crashlytics = RecordingCrashlytics();
    repository = _FailingReminderRepository();
    final container = ProviderContainer.test(
      overrides: [
        authSessionProvider.overrideWith(FakeAuth.new),
        notificationsRepositoryProvider.overrideWithValue(repository),
        fcmNotificationServiceProvider.overrideWith((ref) {
          final service = FcmNotificationService(ref, crashlytics: crashlytics);
          ref.onDispose(service.dispose);
          return service;
        }),
      ],
    );
    service = container.read(fcmNotificationServiceProvider);
  });

  for (final diagnosticsUnavailable in [false, true]) {
    test(
      'failed cart sync remains retryable; diagnostics unavailable=$diagnosticsUnavailable',
      () async {
        crashlytics.unavailable = diagnosticsUnavailable;
        repository.failure = const ApiException(
          message: 'private server response',
          statusCode: 500,
          rawResponse: {'token': 'private token'},
        );
        await service.supervise(service.syncCartReminder);
        expect(repository.cartReminderCalls, 1);
        expect(repository.lastCartReminderHasItems, isNull);
        final report = crashlytics.reports.single;
        expect(report.namedArguments[#fatal], isFalse);
        expect(report.positionalArguments.first, contains('ApiException'));
        expect(report.namedArguments[#information], ['http_status: 500']);
        expect(report.positionalArguments[1], isA<StackTrace>());
        expect(report.toString(), isNot(contains('private')));

        repository.failure = null;
        await service.supervise(service.syncCartReminder);
        expect(repository.cartReminderCalls, 2);
        expect(repository.lastCartReminderHasItems, isFalse);
        await service.supervise(service.syncCartReminder);
        expect(repository.cartReminderCalls, 2);
      },
    );
  }

  test(
    'unexpected synchronous failures retain their stack and are non-fatal',
    () async {
      final stack = StackTrace.current;
      await service.supervise(() {
        Error.throwWithStackTrace(StateError('private details'), stack);
      });
      final report = crashlytics.reports.single;
      expect(report.namedArguments[#fatal], isFalse);
      expect(report.positionalArguments.first, contains('StateError'));
      expect(report.positionalArguments[1], same(stack));
      expect(report.toString(), isNot(contains('private details')));
    },
  );

  test('404 outside the stale-notification path remains observable without fatal escalation', () async {
    await service.supervise(() async => throw const NotFoundException());
    final report = crashlytics.reports.single;
    expect(report.namedArguments[#fatal], isFalse);
    expect(report.namedArguments[#information], ['http_status: 404']);
  });

  for (final error in <Object>[
    const NetworkException(),
    const UnauthorizedException(),
    DioException(
      requestOptions: RequestOptions(),
      type: DioExceptionType.cancel,
    ),
  ]) {
    test(
      '${error.runtimeType} is handled without a crash report and can retry',
      () async {
        repository.failure = error;
        await service.supervise(service.syncCartReminder);
        expect(crashlytics.reports, isEmpty);
        expect(repository.lastCartReminderHasItems, isNull);
        repository.failure = null;
        await service.supervise(service.syncCartReminder);
        expect(repository.cartReminderCalls, 2);
        expect(repository.lastCartReminderHasItems, isFalse);
      },
    );
  }
}

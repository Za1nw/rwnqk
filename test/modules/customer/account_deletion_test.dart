import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/modules/customer/data/account_deletion_repository.dart';
import 'package:rwnaqk_frontend/modules/customer/providers/account_deletion_providers.dart';

class _FakeAccountDeletionRepository implements AccountDeletionRepository {
  bool shouldFailOtp = false;
  String nextSubmitStatus = 'pending_orders';

  @override
  Future<AccountDeletionOtpResponse> requestOtp(String phone) async {
    if (shouldFailOtp) {
      throw Exception('Network error');
    }
    return const AccountDeletionOtpResponse(
      message: 'sent',
      challengeId: '01JTESTCHALLENGE0000000000',
      expiresInSeconds: 300,
    );
  }

  @override
  Future<AccountDeletionVerifyResponse> verifyOtp({
    required String challengeId,
    required String phone,
    required String code,
  }) async {
    return const AccountDeletionVerifyResponse(
      deletionToken: 'token_64_chars',
      request: AccountDeletionRequestModel(
        id: 1,
        status: 'pending_verification',
        blockedReasons: [],
        blockingMessages: [],
        canCancel: true,
      ),
      canDeleteImmediately: false,
      blockingMessages: ['يوجد طلبات حالية قيد المراجعة أو التجهيز أو التوصيل.'],
    );
  }

  @override
  Future<AccountDeletionSubmitResponse> submitRequest(
    String deletionToken,
  ) async {
    return AccountDeletionSubmitResponse(
      request: AccountDeletionRequestModel(
        id: 1,
        status: nextSubmitStatus,
        blockedReasons: nextSubmitStatus == 'pending_orders'
            ? const ['active_orders']
            : const [],
        blockingMessages: nextSubmitStatus == 'pending_orders'
            ? const ['يوجد طلبات حالية قيد المراجعة أو التجهيز أو التوصيل.']
            : const [],
        canCancel: nextSubmitStatus == 'pending_orders',
      ),
      statusToken: nextSubmitStatus == 'pending_orders' ? 'status_tok' : null,
    );
  }

  @override
  Future<AccountDeletionRequestModel> getStatus({String? deletionToken}) async {
    return const AccountDeletionRequestModel(
      id: 1,
      status: 'pending_orders',
      blockedReasons: ['active_orders'],
      blockingMessages: ['يوجد طلبات حالية قيد المراجعة أو التجهيز أو التوصيل.'],
      canCancel: true,
    );
  }

  @override
  Future<AccountDeletionRequestModel> cancelRequest({
    String? deletionToken,
  }) async {
    return const AccountDeletionRequestModel(
      id: 1,
      status: 'cancelled',
      blockedReasons: [],
      blockingMessages: [],
      canCancel: false,
    );
  }
}

void main() {
  test('AccountDeletionNotifier handles OTP, pending_orders, and cancel flow', () async {
    final fakeRepo = _FakeAccountDeletionRepository();
    final container = ProviderContainer(
      overrides: [
        accountDeletionRepositoryProvider.overrideWithValue(fakeRepo),
      ],
    );
    addTearDown(container.dispose);

    final notifier = container.read(accountDeletionProvider.notifier);

    expect(await notifier.requestOtp('771234567'), isTrue);
    expect(container.read(accountDeletionProvider).step, AccountDeletionStep.otpVerify);

    expect(await notifier.verifyOtp('123456'), isTrue);
    final afterVerify = container.read(accountDeletionProvider);
    expect(afterVerify.step, AccountDeletionStep.review);
    expect(afterVerify.canDeleteImmediately, isFalse);

    expect(await notifier.submitDeletion(), isTrue);
    final afterSubmit = container.read(accountDeletionProvider);
    expect(afterSubmit.step, AccountDeletionStep.result);
    expect(afterSubmit.currentRequest?.status, 'pending_orders');
    expect(afterSubmit.deletionToken, 'status_tok');

    expect(await notifier.cancelDeletion(), isTrue);
    expect(
      container.read(accountDeletionProvider).currentRequest?.status,
      'cancelled',
    );
  });

  test('AccountDeletionNotifier captures API error messages', () async {
    final fakeRepo = _FakeAccountDeletionRepository()..shouldFailOtp = true;
    final container = ProviderContainer(
      overrides: [
        accountDeletionRepositoryProvider.overrideWithValue(fakeRepo),
      ],
    );
    addTearDown(container.dispose);

    final notifier = container.read(accountDeletionProvider.notifier);
    expect(await notifier.requestOtp('771234567'), isFalse);
    expect(container.read(accountDeletionProvider).errorMessage, isNotNull);
  });

  test('AccountDeletionRequestModel parses scheduled_at and days_remaining', () {
    final model = AccountDeletionRequestModel.fromJson({
      'id': 5,
      'status': 'scheduled',
      'blocked_reasons': ['active_orders'],
      'blocking_messages': ['يوجد طلبات حالية.'],
      'can_cancel': true,
      'scheduled_at': '2027-01-19T12:00:00Z',
      'days_remaining': 30,
    });

    expect(model.status, 'scheduled');
    expect(model.daysRemaining, 30);
    expect(model.scheduledAt, DateTime.utc(2027, 1, 19, 12));
    expect(model.canCancel, isTrue);
  });
}

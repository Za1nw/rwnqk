import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/di/core_providers.dart';
import 'package:rwnaqk_frontend/core/utils/api_error_utils.dart';
import 'package:rwnaqk_frontend/modules/customer/data/account_deletion_repository.dart';

enum AccountDeletionStep {
  intro,
  otpVerify,
  review,
  result,
}

class AccountDeletionState {
  final AccountDeletionStep step;
  final bool isLoading;
  final String? challengeId;
  final String? deletionToken;
  final String? phone;
  final bool canDeleteImmediately;
  final List<String> blockingMessages;
  final AccountDeletionRequestModel? currentRequest;
  final String? errorMessage;

  const AccountDeletionState({
    this.step = AccountDeletionStep.intro,
    this.isLoading = false,
    this.challengeId,
    this.deletionToken,
    this.phone,
    this.canDeleteImmediately = true,
    this.blockingMessages = const [],
    this.currentRequest,
    this.errorMessage,
  });

  AccountDeletionState copyWith({
    AccountDeletionStep? step,
    bool? isLoading,
    String? challengeId,
    String? deletionToken,
    String? phone,
    bool? canDeleteImmediately,
    List<String>? blockingMessages,
    AccountDeletionRequestModel? currentRequest,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AccountDeletionState(
      step: step ?? this.step,
      isLoading: isLoading ?? this.isLoading,
      challengeId: challengeId ?? this.challengeId,
      deletionToken: deletionToken ?? this.deletionToken,
      phone: phone ?? this.phone,
      canDeleteImmediately: canDeleteImmediately ?? this.canDeleteImmediately,
      blockingMessages: blockingMessages ?? this.blockingMessages,
      currentRequest: currentRequest ?? this.currentRequest,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

final accountDeletionRepositoryProvider = Provider<AccountDeletionRepository>((
  ref,
) {
  return AccountDeletionRepositoryImpl(ref.watch(apiClientProvider));
});

final accountDeletionProvider =
    NotifierProvider.autoDispose<AccountDeletionNotifier, AccountDeletionState>(
      AccountDeletionNotifier.new,
    );

class AccountDeletionNotifier extends Notifier<AccountDeletionState> {
  @override
  AccountDeletionState build() => const AccountDeletionState();

  AccountDeletionRepository get _repo =>
      ref.read(accountDeletionRepositoryProvider);

  Future<void> loadExistingStatus() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final request = await _repo.getStatus();
      if (request.status == 'scheduled' ||
          request.status == 'pending_orders' ||
          request.status == 'ready_for_deletion') {
        state = state.copyWith(
          isLoading: false,
          currentRequest: request,
          canDeleteImmediately: false,
          blockingMessages: request.blockingMessages,
          step: AccountDeletionStep.result,
        );
        return;
      }
      state = state.copyWith(isLoading: false, currentRequest: request);
    } catch (_) {
      // لا يوجد طلب حذف سابق أو انتهت صلاحيته؛ نبدأ من خطوة التحقق
      state = state.copyWith(isLoading: false);
    }
  }

  Future<bool> requestOtp(String phone) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final res = await _repo.requestOtp(phone);
      state = state.copyWith(
        isLoading: false,
        phone: phone.trim(),
        challengeId: res.challengeId,
        step: AccountDeletionStep.otpVerify,
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: ApiErrorUtils.toMessage(e),
      );
      return false;
    }
  }

  Future<bool> verifyOtp(String code) async {
    final challengeId = state.challengeId;
    final phone = state.phone;
    if (challengeId == null || phone == null) {
      state = state.copyWith(errorMessage: 'يرجى طلب رمز التحقق أولاً.');
      return false;
    }

    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final res = await _repo.verifyOtp(
        challengeId: challengeId,
        phone: phone,
        code: code,
      );
      final alreadySubmitted =
          res.request.status == 'scheduled' ||
          res.request.status == 'pending_orders' ||
          res.request.status == 'ready_for_deletion' ||
          res.request.status == 'processing';

      state = state.copyWith(
        isLoading: false,
        deletionToken: res.deletionToken,
        currentRequest: res.request,
        canDeleteImmediately: res.canDeleteImmediately,
        blockingMessages: res.blockingMessages,
        step: alreadySubmitted
            ? AccountDeletionStep.result
            : AccountDeletionStep.review,
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: ApiErrorUtils.toMessage(e),
      );
      return false;
    }
  }

  Future<bool> submitDeletion() async {
    final token = state.deletionToken;
    if (token == null || token.isEmpty) {
      state = state.copyWith(errorMessage: 'تصريح التحقق مفقود أو منتهي.');
      return false;
    }

    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final res = await _repo.submitRequest(token);
      state = state.copyWith(
        isLoading: false,
        currentRequest: res.request,
        deletionToken: res.statusToken ?? token,
        step: AccountDeletionStep.result,
      );

      if (res.request.status == 'scheduled' ||
          res.request.status == 'completed') {
        await ref
            .read(authSessionProvider.notifier)
            .terminateDeletedAccountSession();
      }
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: ApiErrorUtils.toMessage(e),
      );
      return false;
    }
  }

  Future<void> refreshStatus() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final request = await _repo.getStatus(deletionToken: state.deletionToken);
      state = state.copyWith(
        isLoading: false,
        currentRequest: request,
        blockingMessages: request.blockingMessages,
      );
      if (request.status == 'completed') {
        await ref
            .read(authSessionProvider.notifier)
            .terminateDeletedAccountSession();
      }
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: ApiErrorUtils.toMessage(e),
      );
    }
  }

  Future<bool> cancelDeletion() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final request = await _repo.cancelRequest(
        deletionToken: state.deletionToken,
      );
      state = state.copyWith(
        isLoading: false,
        currentRequest: request,
        step: AccountDeletionStep.result,
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: ApiErrorUtils.toMessage(e),
      );
      return false;
    }
  }

  void backToIntro() {
    state = state.copyWith(step: AccountDeletionStep.intro, clearError: true);
  }
}

import 'package:rwnaqk_frontend/core/services/auth/providers/auth_session_providers.dart';
import 'package:rwnaqk_frontend/modules/auth/data/repositories/auth_repository.dart';
import 'package:rwnaqk_frontend/modules/customer/data/models/customer_model.dart';

class LoginResult {
  const LoginResult({
    required this.isSuccess,
    required this.requiresTwoFactor,
    this.requiresPhoneVerification = false,
    this.isBanned = false,
    this.deletionCancelled = false,
    this.message,
    this.token,
    this.customer,
    this.challengeId,
    this.customerId,
  });

  final bool isSuccess;
  final bool requiresTwoFactor;
  final bool requiresPhoneVerification;
  final bool isBanned;
  final bool deletionCancelled;
  final String? message;
  final String? token;
  final CustomerModel? customer;
  final String? challengeId;
  final int? customerId;
}

class LoginService {
  LoginService(this._authRepository, this._session);

  final IAuthRepository _authRepository;
  final AuthSessionNotifier _session;

  Future<LoginResult> login({
    required String phone,
    required String password,
    String? code,
    String? recoveryCode,
  }) async {
    final result = await _authRepository.login(
      phone: phone,
      password: password,
      code: code,
      recoveryCode: recoveryCode,
    );

    if (result.isBanned || result.customer?.isBanned == true) {
      await _session.markAsBanned(
        customerPayload: result.customer,
        reason: result.message,
      );
      return result;
    }

    if (result.requiresPhoneVerification || !result.isSuccess) {
      return result;
    }

    if (result.isSuccess) {
      final token = result.token ?? '';
      CustomerModel? customer = result.customer;

      if (customer != null) {
        // Path A: بيانات العميل متوفرة في استجابة تسجيل الدخول
        if (customer.isBanned == true) {
          await _session.markAsBanned(
            customerPayload: customer,
            reason:
                'تم حظر حسابك. يرجى التواصل مع إدارة المتجر لمزيد من التفاصيل.',
          );
          return LoginResult(
            isSuccess: false,
            requiresTwoFactor: false,
            isBanned: true,
            message:
                'تم حظر حسابك. يرجى التواصل مع إدارة المتجر لمزيد من التفاصيل.',
            customer: customer,
          );
        }

        await _session.startSession(
          accessToken: token,
          customerPayload: customer,
        );
        return result;
      } else {
        // التحقق الاستباقي قبل الانتقال إلى authenticated
        final verifiedCustomer = await _session.bootstrapLoginVerification(
          token: token,
        );

        if (verifiedCustomer == null) {
          final isBannedNow = _session.isCurrentSessionBanned;
          return LoginResult(
            isSuccess: false,
            requiresTwoFactor: false,
            isBanned: isBannedNow,
            message: isBannedNow
                ? (_session.currentErrorMessage ??
                      'تم حظر حسابك. يرجى التواصل مع إدارة المتجر لمزيد من التفاصيل.')
                : 'فشل التحقق من هوية الحساب، يرجى المحاولة مرة أخرى.',
            customer: null,
          );
        }

        return LoginResult(
          isSuccess: true,
          requiresTwoFactor: false,
          isBanned: false,
          message: result.message,
          token: token,
          customer: verifiedCustomer,
        );
      }
    }

    return result;
  }

  Future<LoginResult> verifyRegistrationPhone({
    required String phone,
    required int customerId,
    required String challengeId,
    required String code,
  }) async {
    final result = await _authRepository.verifyRegistrationPhone(
      phone: phone,
      customerId: customerId,
      challengeId: challengeId,
      code: code,
    );

    if (!result.isSuccess || result.token == null || result.customer == null) {
      return result;
    }

    if (result.customer!.isBanned == true) {
      await _session.markAsBanned(customerPayload: result.customer);
      return result;
    }

    await _session.startSession(
      accessToken: result.token!,
      customerPayload: result.customer,
    );
    return result;
  }
}

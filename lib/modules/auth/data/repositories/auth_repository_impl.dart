import 'package:dio/dio.dart';
import 'package:rwnaqk_frontend/core/network/api_client.dart';
import 'package:rwnaqk_frontend/modules/auth/data/auth_endpoints.dart';
import 'package:rwnaqk_frontend/core/network/api_exceptions.dart';
import 'package:rwnaqk_frontend/modules/auth/controllers/login_service.dart';
import 'package:rwnaqk_frontend/modules/auth/data/repositories/auth_repository.dart';
import 'package:rwnaqk_frontend/modules/customer/data/models/customer_model.dart';
import 'package:rwnaqk_frontend/modules/customer/data/models/user_session_model.dart';

/// تطبيق مستودع المصادقة النقي بالاعتماد على Dio و [ApiClient]
class AuthRepositoryImpl implements IAuthRepository {
  AuthRepositoryImpl({required ApiClient apiClient}) : _api = apiClient;

  final ApiClient _api;

  CustomerModel? _customerFrom(dynamic value) {
    if (value is Map<String, dynamic>) {
      return CustomerModel.fromJson(value);
    }
    if (value is Map) {
      return CustomerModel.fromJson(Map<String, dynamic>.from(value));
    }
    return null;
  }

  int? _toInt(dynamic value) {
    if (value is int) return value;
    if (value is String) return int.tryParse(value.trim());
    return null;
  }

  @override
  Future<LoginResult> login({
    required String phone,
    required String password,
    String? code,
    String? recoveryCode,
    String? deviceName,
  }) async {
    final payload = <String, dynamic>{
      'phone': phone.trim(),
      'password': password,
      if (code != null && code.isNotEmpty) 'code': code,
      if (recoveryCode != null && recoveryCode.isNotEmpty)
        'recovery_code': recoveryCode,
      'device_name': deviceName ?? 'rwnaqk-mobile',
    };

    try {
      final response = await _api.post<dynamic>(
        AuthEndpoints.login,
        data: payload,
      );

      final data = response.data;
      if (data is! Map<String, dynamic>) {
        throw const FormatException('استجابة تسجيل الدخول غير صالحة من الخادم');
      }

      if (data['requires_phone_verification'] == true) {
        return LoginResult(
          isSuccess: false,
          requiresTwoFactor: false,
          requiresPhoneVerification: true,
          message: data['message'] as String?,
          challengeId: data['challenge_id']?.toString(),
          customerId: _toInt(data['customer_id']),
        );
      }

      if (data['two_factor'] == true || data['two_factor_required'] == true) {
        return LoginResult(
          isSuccess: false,
          requiresTwoFactor: true,
          message: data['message'] as String?,
        );
      }

      final customer = _customerFrom(data['customer']);

      final isBanned =
          data['error_code'] == 'ACCOUNT_BANNED' ||
          data['is_banned'] == true ||
          customer?.isBanned == true;

      if (isBanned) {
        return LoginResult(
          isSuccess: false,
          requiresTwoFactor: false,
          isBanned: true,
          message:
              data['message'] as String? ??
              'تم حظر حسابك. يرجى التواصل مع إدارة المتجر لمزيد من التفاصيل.',
          customer: customer,
        );
      }

      final token = data['token'] as String?;

      return LoginResult(
        isSuccess: token != null && token.isNotEmpty,
        requiresTwoFactor: false,
        deletionCancelled: data['deletion_cancelled'] == true,
        message: data['message'] as String?,
        token: token,
        customer: customer,
      );
    } on AccountBannedException catch (bannedEx) {
      return LoginResult(
        isSuccess: false,
        requiresTwoFactor: false,
        isBanned: true,
        message: bannedEx.message,
        customer: _customerFrom(bannedEx.customerData),
      );
    }
  }

  @override
  Future<LoginResult> register({
    required String firstName,
    required String lastName,
    required String phone,
    required String email,
    required String country,
    required String governorate,
    required String password,
    required String passwordConfirmation,
    required bool termsAccepted,
    required bool privacyPolicyAccepted,
    String? gender,
    String? deviceName,
  }) async {
    final payload = <String, dynamic>{
      'first_name': firstName.trim(),
      'last_name': lastName.trim(),
      if (gender != null && gender.trim().isNotEmpty) 'gender': gender.trim(),
      'phone': phone.trim(),
      if (email.trim().isNotEmpty) 'email': email.trim().toLowerCase(),
      'country': country.trim(),
      'governorate': governorate.trim(),
      'password': password,
      'password_confirmation': passwordConfirmation,
      'terms_accepted': termsAccepted,
      'privacy_policy_accepted': privacyPolicyAccepted,
      'device_name': deviceName ?? 'rwnaqk-mobile',
    };

    try {
      final response = await _api.post<dynamic>(
        AuthEndpoints.register,
        data: payload,
      );

      final data = response.data;
      if (data is! Map<String, dynamic>) {
        throw const FormatException('استجابة التسجيل غير صالحة من الخادم');
      }

      final customer = _customerFrom(data['customer']);

      final isBanned =
          data['error_code'] == 'ACCOUNT_BANNED' ||
          data['is_banned'] == true ||
          customer?.isBanned == true;

      if (isBanned) {
        return LoginResult(
          isSuccess: false,
          requiresTwoFactor: false,
          isBanned: true,
          message:
              data['message'] as String? ??
              'تم حظر حسابك. يرجى التواصل مع إدارة المتجر لمزيد من التفاصيل.',
          customer: customer,
        );
      }

      return LoginResult(
        isSuccess: false,
        requiresTwoFactor: false,
        requiresPhoneVerification: data['requires_phone_verification'] == true,
        message: data['message'] as String?,
        customer: customer,
        challengeId: data['challenge_id']?.toString(),
        customerId: _toInt(data['customer_id']),
      );
    } on AccountBannedException catch (bannedEx) {
      return LoginResult(
        isSuccess: false,
        requiresTwoFactor: false,
        isBanned: true,
        message: bannedEx.message,
        customer: _customerFrom(bannedEx.customerData),
      );
    }
  }

  @override
  Future<LoginResult> verifyRegistrationPhone({
    required String phone,
    required int customerId,
    required String challengeId,
    required String code,
  }) async {
    final response = await _api.post<dynamic>(
      AuthEndpoints.verifyRegistrationPhone,
      data: <String, dynamic>{
        'phone': phone.trim(),
        'customer_id': customerId,
        'challenge_id': challengeId,
        'code': code.trim(),
        'device_name': 'rwnaqk-mobile',
      },
    );

    final data = response.data;
    if (data is! Map<String, dynamic>) {
      throw const FormatException('استجابة تأكيد الهاتف غير صالحة من الخادم');
    }

    final customer = _customerFrom(data['customer']);
    final token = data['token']?.toString();
    return LoginResult(
      isSuccess: token != null && token.isNotEmpty && customer != null,
      requiresTwoFactor: false,
      message: data['message']?.toString(),
      token: token,
      customer: customer,
    );
  }

  @override
  Future<PhoneOtpChallenge> resendRegistrationOtp({
    required String phone,
    required int customerId,
  }) async {
    final response = await _api.post<dynamic>(
      AuthEndpoints.resendRegistrationOtp,
      data: <String, dynamic>{'phone': phone.trim(), 'customer_id': customerId},
    );
    final data = response.data;
    if (data is! Map<String, dynamic> || data['challenge_id'] == null) {
      throw const FormatException('استجابة إعادة إرسال الرمز غير صالحة');
    }
    return PhoneOtpChallenge(
      challengeId: data['challenge_id'].toString(),
      message: data['message']?.toString(),
    );
  }

  @override
  Future<PhoneOtpChallenge> requestPhoneChange({
    required String phone,
    required String currentPassword,
  }) async {
    final response = await _api.post<dynamic>(
      AuthEndpoints.requestPhoneChange,
      data: <String, dynamic>{
        'phone': phone.trim(),
        'current_password': currentPassword,
      },
    );
    final data = response.data;
    if (data is! Map<String, dynamic> || data['challenge_id'] == null) {
      throw const FormatException('استجابة طلب تغيير الهاتف غير صالحة');
    }
    return PhoneOtpChallenge(challengeId: data['challenge_id'].toString());
  }

  @override
  Future<void> verifyPhoneChange({
    required String phone,
    required String challengeId,
    required String code,
  }) async {
    await _api.post<dynamic>(
      AuthEndpoints.verifyPhoneChange,
      data: <String, dynamic>{
        'phone': phone.trim(),
        'challenge_id': challengeId,
        'code': code.trim(),
      },
    );
  }

  @override
  Future<CustomerModel> me() async {
    final response = await _api.get<dynamic>(AuthEndpoints.me);
    final data = response.data;
    if (data is Map<String, dynamic> &&
        data['customer'] is Map<String, dynamic>) {
      return CustomerModel.fromJson(data['customer'] as Map<String, dynamic>);
    }
    throw const FormatException('تعذر قراءة بيانات المستخدم من الخادم');
  }

  @override
  Future<void> logout() async {
    await _api.post<dynamic>(AuthEndpoints.logout);
  }

  @override
  Future<PhoneOtpChallenge> requestPasswordReset({
    required String phone,
  }) async {
    final response = await _api.post<dynamic>(
      AuthEndpoints.requestPasswordReset,
      data: <String, dynamic>{'phone': phone.trim()},
    );
    final data = response.data;
    if (data is! Map<String, dynamic> || data['challenge_id'] == null) {
      throw const FormatException('استجابة طلب رمز الاستعادة غير صالحة');
    }
    return PhoneOtpChallenge(
      challengeId: data['challenge_id'].toString(),
      message: data['message']?.toString(),
    );
  }

  @override
  Future<void> resetPassword({
    required String phone,
    required String challengeId,
    required String code,
    required String password,
  }) async {
    await _api.post<dynamic>(
      AuthEndpoints.resetPassword,
      data: <String, dynamic>{
        'phone': phone.trim(),
        'challenge_id': challengeId,
        'code': code.trim(),
        'password': password,
        'password_confirmation': password,
      },
    );
  }

  @override
  Future<CustomerModel> updateProfile({
    String? firstName,
    String? lastName,
    String? name,
    String? email,
    String? mobile,
    String? gender,
    String? dateOfBirth,
    String? avatarFilePath,
  }) async {
    final Map<String, dynamic> fields = <String, dynamic>{
      if (firstName != null && firstName.trim().isNotEmpty)
        'first_name': firstName.trim(),
      if (lastName != null && lastName.trim().isNotEmpty)
        'last_name': lastName.trim(),
      if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
      if (email != null && email.trim().isNotEmpty)
        'email': email.trim().toLowerCase(),
      if (gender != null && gender.trim().isNotEmpty) 'gender': gender.trim(),
      if (dateOfBirth != null && dateOfBirth.trim().isNotEmpty)
        'date_of_birth': dateOfBirth.trim(),
    };

    dynamic postData;
    if (avatarFilePath != null && avatarFilePath.isNotEmpty) {
      final multipartFile = await MultipartFile.fromFile(
        avatarFilePath,
        filename: avatarFilePath.split(RegExp(r'[\\/]')).last,
      );
      postData = FormData.fromMap(<String, dynamic>{
        ...fields,
        'avatar': multipartFile,
      });
    } else {
      postData = fields;
    }

    final response = await _api.post<dynamic>(
      AuthEndpoints.updateProfile,
      data: postData,
    );

    final data = response.data;
    if (data is Map<String, dynamic> &&
        data['customer'] is Map<String, dynamic>) {
      return CustomerModel.fromJson(data['customer'] as Map<String, dynamic>);
    }
    throw const FormatException('استجابة تحديث الملف الشخصي غير صالحة');
  }

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
    required String newPasswordConfirmation,
  }) async {
    await _api.post<dynamic>(
      AuthEndpoints.changePassword,
      data: <String, dynamic>{
        'current_password': currentPassword,
        'password': newPassword,
        'password_confirmation': newPasswordConfirmation,
      },
    );
  }

  @override
  Future<List<UserSessionModel>> getSessions() async {
    final response = await _api.get<dynamic>(AuthEndpoints.sessions);
    final data = response.data;
    if (data is Map<String, dynamic> && data['sessions'] is List) {
      final list = data['sessions'] as List;
      return list
          .whereType<Map<String, dynamic>>()
          .map((item) => UserSessionModel.fromJson(item))
          .toList();
    }
    return const [];
  }

  @override
  Future<void> revokeSession(int id) async {
    await _api.delete<dynamic>(AuthEndpoints.revokeSession(id));
  }

  @override
  Future<void> revokeOtherSessions() async {
    await _api.post<dynamic>(AuthEndpoints.revokeOtherSessions);
  }
}

import 'package:dio/dio.dart';
import 'package:rwnaqk_frontend/core/network/api_client.dart';
import 'package:rwnaqk_frontend/modules/auth/data/auth_endpoints.dart';

class AccountDeletionOtpResponse {
  final String message;
  final String challengeId;
  final int expiresInSeconds;

  const AccountDeletionOtpResponse({
    required this.message,
    required this.challengeId,
    required this.expiresInSeconds,
  });

  factory AccountDeletionOtpResponse.fromJson(Map<String, dynamic> json) {
    return AccountDeletionOtpResponse(
      message: (json['message'] ?? '').toString(),
      challengeId: (json['challenge_id'] ?? '').toString(),
      expiresInSeconds: (json['expires_in_seconds'] as num?)?.toInt() ?? 300,
    );
  }
}

class AccountDeletionRequestModel {
  final int id;
  final String status;
  final List<String> blockedReasons;
  final List<String> blockingMessages;
  final bool canCancel;
  final DateTime? scheduledAt;
  final int? daysRemaining;

  const AccountDeletionRequestModel({
    required this.id,
    required this.status,
    required this.blockedReasons,
    required this.blockingMessages,
    required this.canCancel,
    this.scheduledAt,
    this.daysRemaining,
  });

  factory AccountDeletionRequestModel.fromJson(Map<String, dynamic> json) {
    final rawReasons = json['blocked_reasons'];
    final rawMessages = json['blocking_messages'];
    final rawScheduledAt = json['scheduled_at']?.toString();
    return AccountDeletionRequestModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      status: (json['status'] ?? '').toString(),
      blockedReasons: rawReasons is List
          ? rawReasons.map((e) => e.toString()).toList()
          : const [],
      blockingMessages: rawMessages is List
          ? rawMessages.map((e) => e.toString()).toList()
          : const [],
      canCancel: json['can_cancel'] == true,
      scheduledAt: rawScheduledAt != null && rawScheduledAt.isNotEmpty
          ? DateTime.tryParse(rawScheduledAt)
          : null,
      daysRemaining: (json['days_remaining'] as num?)?.toInt(),
    );
  }
}

class AccountDeletionVerifyResponse {
  final String deletionToken;
  final AccountDeletionRequestModel request;
  final bool canDeleteImmediately;
  final List<String> blockingMessages;

  const AccountDeletionVerifyResponse({
    required this.deletionToken,
    required this.request,
    required this.canDeleteImmediately,
    required this.blockingMessages,
  });

  factory AccountDeletionVerifyResponse.fromJson(Map<String, dynamic> json) {
    final eligibility =
        (json['eligibility'] as Map<String, dynamic>?) ?? const {};
    final rawMessages = eligibility['blocking_messages'];
    return AccountDeletionVerifyResponse(
      deletionToken: (json['deletion_token'] ?? '').toString(),
      request: AccountDeletionRequestModel.fromJson(
        (json['request'] as Map<String, dynamic>?) ?? const {},
      ),
      canDeleteImmediately: eligibility['can_delete_immediately'] == true,
      blockingMessages: rawMessages is List
          ? rawMessages.map((e) => e.toString()).toList()
          : const [],
    );
  }
}

class AccountDeletionSubmitResponse {
  final AccountDeletionRequestModel request;
  final String? statusToken;

  const AccountDeletionSubmitResponse({
    required this.request,
    this.statusToken,
  });

  factory AccountDeletionSubmitResponse.fromJson(Map<String, dynamic> json) {
    return AccountDeletionSubmitResponse(
      request: AccountDeletionRequestModel.fromJson(
        (json['request'] as Map<String, dynamic>?) ?? const {},
      ),
      statusToken: json['status_token']?.toString(),
    );
  }
}

abstract class AccountDeletionRepository {
  Future<AccountDeletionOtpResponse> requestOtp(String phone);
  Future<AccountDeletionVerifyResponse> verifyOtp({
    required String challengeId,
    required String phone,
    required String code,
  });
  Future<AccountDeletionSubmitResponse> submitRequest(String deletionToken);
  Future<AccountDeletionRequestModel> getStatus({String? deletionToken});
  Future<AccountDeletionRequestModel> cancelRequest({String? deletionToken});
}

class AccountDeletionRepositoryImpl implements AccountDeletionRepository {
  final ApiClient _apiClient;

  AccountDeletionRepositoryImpl(this._apiClient);

  @override
  Future<AccountDeletionOtpResponse> requestOtp(String phone) async {
    final response = await _apiClient.post(
      AuthEndpoints.accountDeletionRequestOtp,
      data: {'phone': phone.trim()},
    );
    return AccountDeletionOtpResponse.fromJson(
      Map<String, dynamic>.from(response.data as Map),
    );
  }

  @override
  Future<AccountDeletionVerifyResponse> verifyOtp({
    required String challengeId,
    required String phone,
    required String code,
  }) async {
    final response = await _apiClient.post(
      AuthEndpoints.accountDeletionVerifyOtp,
      data: {
        'challenge_id': challengeId,
        'phone': phone.trim(),
        'code': code.trim(),
      },
    );
    return AccountDeletionVerifyResponse.fromJson(
      Map<String, dynamic>.from(response.data as Map),
    );
  }

  @override
  Future<AccountDeletionSubmitResponse> submitRequest(String deletionToken) async {
    final response = await _apiClient.post(
      AuthEndpoints.accountDeletionRequest,
      data: const {},
      options: Options(headers: {'X-Deletion-Token': deletionToken}),
    );
    return AccountDeletionSubmitResponse.fromJson(
      Map<String, dynamic>.from(response.data as Map),
    );
  }

  @override
  Future<AccountDeletionRequestModel> getStatus({String? deletionToken}) async {
    final response = await _apiClient.get(
      AuthEndpoints.accountDeletionStatus,
      options: deletionToken != null && deletionToken.isNotEmpty
          ? Options(headers: {'X-Deletion-Token': deletionToken})
          : null,
    );
    final data = Map<String, dynamic>.from(response.data as Map);
    return AccountDeletionRequestModel.fromJson(
      Map<String, dynamic>.from(data['request'] as Map),
    );
  }

  @override
  Future<AccountDeletionRequestModel> cancelRequest({
    String? deletionToken,
  }) async {
    final response = await _apiClient.post(
      AuthEndpoints.accountDeletionCancel,
      data: const {},
      options: deletionToken != null && deletionToken.isNotEmpty
          ? Options(headers: {'X-Deletion-Token': deletionToken})
          : null,
    );
    final data = Map<String, dynamic>.from(response.data as Map);
    return AccountDeletionRequestModel.fromJson(
      Map<String, dynamic>.from(data['request'] as Map),
    );
  }
}

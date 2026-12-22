import '../../../../core/error/app_exception.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_endpoints.dart';
import '../../domain/entities/auth_session.dart';
import '../../domain/entities/auth_user.dart';
import '../models/auth_tokens_model.dart';
import '../models/auth_user_model.dart';

/// Talks to `mcb-auth-service` through `mcb-api-gateway` (`/api/v1/auth/*`).
class AuthRemoteDataSource {
  AuthRemoteDataSource(this._api);

  final ApiClient _api;

  Future<AuthSession> login({
    required String email,
    required String password,
  }) async {
    final json = await _api.postJson(
      AuthEndpoints.login,
      body: {'email': email, 'password': password},
    );
    return _parseSession(json);
  }

  Future<AuthSession> register({
    required String email,
    required String password,
    String? name,
    String? phone,
  }) async {
    final json = await _api.postJson(
      AuthEndpoints.register,
      body: {
        'email': email,
        'password': password,
        if (name != null) 'name': name,
        if (phone != null) 'phone': phone,
      },
    );
    return _parseSession(json);
  }

  Future<void> requestLoginCode({required String phone}) async {
    await _api.postJson(AuthEndpoints.requestOtp, body: {'phone': phone});
  }

  Future<AuthSession> verifyLoginCode({
    required String phone,
    required String code,
    String? name,
  }) async {
    final json = await _api.postJson(
      AuthEndpoints.verifyOtp,
      body: {
        'phone': phone,
        'code': code,
        if (name != null) 'name': name,
      },
    );
    return _parseSession(json);
  }

  Future<AuthUser> fetchMe() async {
    final json = await _api.getJson(AuthEndpoints.me);
    final user = json['user'];
    if (user is! Map) {
      throw const AppException(
        'Unexpected response from the auth service.',
        kind: AppExceptionKind.server,
      );
    }
    try {
      return AuthUserModel.fromJson(Map<String, dynamic>.from(user));
    } on FormatException catch (error) {
      throw AppException(
        'Unexpected response from the auth service.',
        kind: AppExceptionKind.server,
        cause: error,
      );
    }
  }

  Future<void> logout() async {
    await _api.postJson(AuthEndpoints.logout);
  }

  AuthSession _parseSession(Map<String, dynamic> json) {
    try {
      final userJson = json['user'];
      final tokensJson = json['tokens'];
      if (userJson is! Map || tokensJson is! Map) {
        throw const FormatException('Missing user or tokens in response');
      }
      return AuthSession(
        user: AuthUserModel.fromJson(Map<String, dynamic>.from(userJson)),
        tokens: AuthTokensModel.fromJson(
          Map<String, dynamic>.from(tokensJson),
        ),
      );
    } on FormatException catch (error) {
      throw AppException(
        'Unexpected response from the auth service.',
        kind: AppExceptionKind.server,
        cause: error,
      );
    }
  }
}

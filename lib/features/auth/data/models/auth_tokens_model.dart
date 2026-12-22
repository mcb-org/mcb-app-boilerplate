import '../../domain/entities/auth_tokens.dart';

/// JSON mapping for `{ accessToken, refreshToken }`.
class AuthTokensModel {
  const AuthTokensModel._();

  static AuthTokens fromJson(Map<String, dynamic> json) {
    final accessToken = json['accessToken']?.toString() ?? '';
    final refreshToken = json['refreshToken']?.toString() ?? '';
    if (accessToken.isEmpty || refreshToken.isEmpty) {
      throw const FormatException(
        'Token payload is missing accessToken or refreshToken',
      );
    }
    return AuthTokens(
      accessToken: accessToken,
      refreshToken: refreshToken,
    );
  }

  static Map<String, dynamic> toJson(AuthTokens tokens) {
    return {
      'accessToken': tokens.accessToken,
      'refreshToken': tokens.refreshToken,
    };
  }
}

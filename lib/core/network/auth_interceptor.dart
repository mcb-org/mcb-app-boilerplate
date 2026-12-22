import 'package:dio/dio.dart';

import '../../features/auth/data/models/auth_tokens_model.dart';
import '../services/session_manager.dart';
import 'api_endpoints.dart';

/// Attaches the bearer token and refreshes it on `401`.
///
/// Implemented as a [QueuedInterceptorsWrapper] so only one refresh call runs at
/// a time; concurrent 401s wait for the rotation and are retried with the new
/// access token. The retried request goes through [retryDio], a plain Dio with
/// no auth interceptor, which avoids re-entering the queue while it is locked.
class AuthInterceptor extends QueuedInterceptorsWrapper {
  AuthInterceptor({
    required SessionManager sessionManager,
    required Dio retryDio,
    required Dio refreshDio,
    this.onTokenRotated,
    this.onSessionExpired,
  }) : _sessionManager = sessionManager,
       _retryDio = retryDio,
       _refreshDio = refreshDio;

  final SessionManager _sessionManager;
  final Dio _retryDio;
  final Dio _refreshDio;
  final void Function(String accessToken)? onTokenRotated;
  final Future<void> Function()? onSessionExpired;

  static const _retriedFlag = 'mcb_retried_after_refresh';

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final token = _sessionManager.accessToken;
    final isPublic = AuthEndpoints.isPublicPath(options.path);
    if (token != null && token.isNotEmpty && !isPublic) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) async {
    final status = err.response?.statusCode;
    final request = err.requestOptions;
    final isAuthAttempt = request.extra[_retriedFlag] == true ||
        AuthEndpoints.isPublicPath(request.path);

    if (status != 401 || isAuthAttempt) {
      handler.next(err);
      return;
    }

    final refreshToken = _sessionManager.refreshToken;
    if (refreshToken == null || refreshToken.isEmpty) {
      await _expireSession();
      handler.next(err);
      return;
    }

    try {
      final response = await _refreshDio.post<Map<String, dynamic>>(
        AuthEndpoints.refresh,
        data: {'refreshToken': refreshToken},
        options: Options(contentType: Headers.jsonContentType),
      );
      final body = response.data;
      final tokensJson = body?['tokens'];
      if (tokensJson is! Map) {
        throw const FormatException('Refresh response is missing tokens');
      }
      final tokens = AuthTokensModel.fromJson(
        Map<String, dynamic>.from(tokensJson),
      );
      await _sessionManager.updateTokens(tokens);
      onTokenRotated?.call(tokens.accessToken);

      request.headers['Authorization'] = 'Bearer ${tokens.accessToken}';
      request.extra[_retriedFlag] = true;
      final retried = await _retryDio.fetch<dynamic>(request);
      handler.resolve(retried);
    } catch (_) {
      await _expireSession();
      handler.next(err);
    }
  }

  Future<void> _expireSession() async {
    final wasAuthenticated = _sessionManager.isAuthenticated;
    await _sessionManager.clear();
    if (wasAuthenticated) {
      await onSessionExpired?.call();
    }
  }
}

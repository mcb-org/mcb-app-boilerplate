import 'package:dio/dio.dart';

import '../config/env_config.dart';
import '../error/app_exception.dart';
import '../services/session_manager.dart';
import 'auth_interceptor.dart';
import 'correlation_interceptor.dart';
import 'retry_interceptor.dart';

/// Thin REST client over [Dio] with the gateway-aligned interceptor pipeline.
///
/// * sends only `Authorization: Bearer <token>` (never custom identity headers),
/// * sets an explicit `Content-Type: application/json` on mutations,
/// * adds a correlation id,
/// * refreshes tokens once on `401` and retries with the rotated token,
/// * retries transient `502`/`503`/`504`/`429` failures with backoff.
class ApiClient {
  ApiClient({
    required EnvConfig env,
    required SessionManager sessionManager,
    Future<void> Function()? onSessionExpired,
    void Function(String accessToken)? onTokenRotated,
  }) : _env = env {
    final baseOptions = BaseOptions(
      baseUrl: env.gatewayBaseUrl,
      connectTimeout: env.connectTimeout,
      receiveTimeout: env.requestTimeout,
      sendTimeout: env.connectTimeout,
      headers: const {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      },
      responseType: ResponseType.json,
      validateStatus: (status) =>
          status != null && status >= 200 && status < 300,
    );

    _dio = Dio(baseOptions);
    final retryDio = Dio(baseOptions);
    final refreshDio = Dio(baseOptions);

    // Plain Dio instances used for retries/refresh do not re-enter the auth
    // queue; they still need correlation ids for end-to-end tracing.
    retryDio.interceptors.add(const CorrelationInterceptor());
    refreshDio.interceptors.add(const CorrelationInterceptor());

    _dio.interceptors.add(const CorrelationInterceptor());
    _dio.interceptors.add(
      AuthInterceptor(
        sessionManager: sessionManager,
        retryDio: retryDio,
        refreshDio: refreshDio,
        onTokenRotated: onTokenRotated,
        onSessionExpired: onSessionExpired,
      ),
    );
    _dio.interceptors.add(RetryInterceptor(dio: retryDio));
  }

  final EnvConfig _env;
  late final Dio _dio;

  /// Exposed for tests and advanced integrations (e.g. media uploads).
  Dio get raw => _dio;

  EnvConfig get env => _env;

  Future<Map<String, dynamic>> getJson(
    String path, {
    Map<String, dynamic>? query,
    CancelToken? cancelToken,
  }) async {
    return _requestMap(
      () => _dio.get<dynamic>(
        path,
        queryParameters: query,
        cancelToken: cancelToken,
      ),
    );
  }

  Future<Map<String, dynamic>> postJson(
    String path, {
    Object? body,
    Map<String, dynamic>? query,
    CancelToken? cancelToken,
  }) async {
    return _requestMap(
      () => _dio.post<dynamic>(
        path,
        data: body,
        queryParameters: query,
        cancelToken: cancelToken,
        options: Options(contentType: Headers.jsonContentType),
      ),
    );
  }

  Future<Map<String, dynamic>> patchJson(
    String path, {
    Object? body,
    CancelToken? cancelToken,
  }) async {
    return _requestMap(
      () => _dio.patch<dynamic>(
        path,
        data: body,
        cancelToken: cancelToken,
        options: Options(contentType: Headers.jsonContentType),
      ),
    );
  }

  Future<Map<String, dynamic>> putJson(
    String path, {
    Object? body,
    CancelToken? cancelToken,
  }) async {
    return _requestMap(
      () => _dio.put<dynamic>(
        path,
        data: body,
        cancelToken: cancelToken,
        options: Options(contentType: Headers.jsonContentType),
      ),
    );
  }

  Future<Map<String, dynamic>> deleteJson(
    String path, {
    CancelToken? cancelToken,
  }) async {
    return _requestMap(
      () => _dio.delete<dynamic>(path, cancelToken: cancelToken),
    );
  }

  Future<Map<String, dynamic>> _requestMap(
    Future<Response<dynamic>> Function() run,
  ) async {
    try {
      final response = await run();
      final data = response.data;
      if (data is Map<String, dynamic>) return data;
      if (data is Map) return Map<String, dynamic>.from(data);
      if (data == null) return <String, dynamic>{};
      throw AppException(
        'Unexpected response from the server.',
        kind: AppExceptionKind.server,
      );
    } on AppException {
      rethrow;
    } on DioException catch (error) {
      throw mapDioError(error);
    } catch (error) {
      throw AppException(
        'Something went wrong. Please try again.',
        cause: error,
      );
    }
  }
}

/// Maps transport errors to user-safe [AppException] messages.
AppException mapDioError(DioException error) {
  final response = error.response;
  final status = response?.statusCode;
  final message = _serverMessage(response?.data);

  switch (error.type) {
    case DioExceptionType.connectionTimeout:
    case DioExceptionType.sendTimeout:
    case DioExceptionType.receiveTimeout:
    case DioExceptionType.transformTimeout:
      return AppException(
        'The request timed out. Please check your connection and try again.',
        kind: AppExceptionKind.timeout,
        isRetryable: true,
        cause: error,
      );
    case DioExceptionType.connectionError:
      return AppException(
        'Could not reach the server. Please check your internet connection.',
        kind: AppExceptionKind.network,
        isRetryable: true,
        cause: error,
      );
    case DioExceptionType.badCertificate:
      return AppException(
        'Secure connection failed. Please try again on a trusted network.',
        kind: AppExceptionKind.network,
        cause: error,
      );
    case DioExceptionType.cancel:
      return AppException('Request cancelled.', cause: error);
    case DioExceptionType.badResponse:
    case DioExceptionType.unknown:
      break;
  }

  if (status == 401) {
    return AppException(
      message ?? 'Your session has expired. Please sign in again.',
      kind: AppExceptionKind.unauthorized,
      statusCode: status,
      cause: error,
    );
  }
  if (status == 403) {
    return AppException(
      message ?? 'You do not have permission to do that.',
      kind: AppExceptionKind.forbidden,
      statusCode: status,
      cause: error,
    );
  }
  if (status == 404) {
    return AppException(
      message ?? 'The requested item was not found.',
      kind: AppExceptionKind.notFound,
      statusCode: status,
      cause: error,
    );
  }
  if (status == 409) {
    return AppException(
      message ??
          'That action conflicts with the current state. Please refresh.',
      kind: AppExceptionKind.conflict,
      statusCode: status,
      cause: error,
    );
  }
  if (status == 400 || status == 422) {
    return AppException(
      message ?? 'Please check the information you entered.',
      kind: AppExceptionKind.validation,
      statusCode: status,
      cause: error,
    );
  }
  if (status == 429) {
    return AppException(
      message ?? 'Too many requests. Please wait a moment and try again.',
      kind: AppExceptionKind.rateLimited,
      statusCode: status,
      retryAfter: _retryAfter(response?.headers),
      isRetryable: true,
      cause: error,
    );
  }
  if (status == 502) {
    return AppException(
      message ?? 'The service is temporarily unavailable. Please try again.',
      kind: AppExceptionKind.server,
      statusCode: status,
      isRetryable: true,
      cause: error,
    );
  }
  if (status == 503) {
    return AppException(
      message ?? 'This service is currently disabled. Please try again later.',
      kind: AppExceptionKind.server,
      statusCode: status,
      isRetryable: true,
      cause: error,
    );
  }
  if (status != null && status >= 500) {
    return AppException(
      message ?? 'The server had a problem. Please try again shortly.',
      kind: AppExceptionKind.server,
      statusCode: status,
      isRetryable: true,
      cause: error,
    );
  }
  return AppException(
    message ?? 'Something went wrong. Please try again.',
    statusCode: status,
    cause: error,
  );
}

String? _serverMessage(Object? data) {
  if (data is Map) {
    final value = data['message'] ?? data['error'];
    if (value is String && value.trim().isNotEmpty) return value.trim();
    if (value is List) {
      final parts = value
          .map((item) => item is Map ? (item['message'] ?? item['msg']) : item)
          .whereType<Object>()
          .map((item) => item.toString())
          .where((item) => item.isNotEmpty)
          .toList();
      if (parts.isNotEmpty) return parts.join(', ');
    }
  }
  if (data is String &&
      data.trim().isNotEmpty &&
      !data.trim().startsWith('<')) {
    return data.trim();
  }
  return null;
}

Duration? _retryAfter(Headers? headers) {
  final raw = headers?.value('retry-after');
  if (raw == null) return null;
  final seconds = int.tryParse(raw.trim());
  if (seconds != null && seconds >= 0) return Duration(seconds: seconds);
  return null;
}

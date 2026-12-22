import 'dart:math';

import 'package:dio/dio.dart';

/// Retries transient failures with exponential backoff and jitter.
///
/// Only idempotent requests are retried so a duplicated `POST` can never create
/// two bookings or record cash twice. `429` responses honour `Retry-After`.
/// Jitter avoids a fleet of field devices retrying in lock-step behind CGNAT.
class RetryInterceptor extends Interceptor {
  RetryInterceptor({
    required Dio dio,
    this.maxAttempts = 3,
    this.baseDelay = const Duration(milliseconds: 500),
    this.maxDelay = const Duration(seconds: 8),
    Random? random,
  })  : _dio = dio,
        _random = random ?? Random();

  final Dio _dio;
  final int maxAttempts;
  final Duration baseDelay;
  final Duration maxDelay;
  final Random _random;

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) async {
    final options = err.requestOptions;
    final attempt = (options.extra['retryAttempt'] as int?) ?? 0;

    if (!_isRetryableMethod(options.method) ||
        attempt >= maxAttempts ||
        !_shouldRetry(err)) {
      handler.next(err);
      return;
    }

    final delay = _retryAfter(err) ?? _backoff(attempt);
    await Future<void>.delayed(delay);

    final nextAttempt = attempt + 1;
    options.extra['retryAttempt'] = nextAttempt;
    try {
      final response = await _dio.fetch<dynamic>(options);
      handler.resolve(response);
    } on DioException catch (retryError) {
      final retryOptions = retryError.requestOptions;
      if (nextAttempt < maxAttempts && _shouldRetry(retryError)) {
        final persisted = DioException(
          requestOptions: retryOptions..extra['retryAttempt'] = nextAttempt,
          response: retryError.response,
          type: retryError.type,
          error: retryError.error,
          message: retryError.message,
        );
        // Continue the retry loop with the persisted attempt counter.
        return _retryAgain(persisted, handler, nextAttempt);
      }
      handler.next(retryError);
    }
  }

  Future<void> _retryAgain(
    DioException err,
    ErrorInterceptorHandler handler,
    int attempt,
  ) async {
    final options = err.requestOptions;
    if (attempt >= maxAttempts || !_shouldRetry(err)) {
      handler.next(err);
      return;
    }
    final delay = _retryAfter(err) ?? _backoff(attempt);
    await Future<void>.delayed(delay);
    final nextAttempt = attempt + 1;
    options.extra['retryAttempt'] = nextAttempt;
    try {
      final response = await _dio.fetch<dynamic>(options);
      handler.resolve(response);
    } on DioException catch (retryError) {
      if (nextAttempt < maxAttempts && _shouldRetry(retryError)) {
        final persisted = DioException(
          requestOptions: retryError.requestOptions
            ..extra['retryAttempt'] = nextAttempt,
          response: retryError.response,
          type: retryError.type,
          error: retryError.error,
          message: retryError.message,
        );
        await _retryAgain(persisted, handler, nextAttempt);
      } else {
        handler.next(retryError);
      }
    }
  }

  bool _isRetryableMethod(String method) {
    final upper = method.toUpperCase();
    return upper == 'GET' || upper == 'HEAD';
  }

  bool _shouldRetry(DioException error) {
    final status = error.response?.statusCode;
    if (status != null) {
      return status == 429 || status == 502 || status == 503 || status == 504;
    }
    return error.type == DioExceptionType.connectionError ||
        error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout ||
        error.type == DioExceptionType.sendTimeout;
  }

  Duration _backoff(int attempt) {
    final exponentialMs = baseDelay.inMilliseconds * pow(2, attempt);
    final cappedMs = min(exponentialMs.toDouble(), maxDelay.inMilliseconds);
    final jitterMs = _random.nextInt(max(1, baseDelay.inMilliseconds));
    return Duration(milliseconds: cappedMs.round() + jitterMs);
  }

  Duration? _retryAfter(DioException error) {
    final headers = error.response?.headers;
    final raw = headers?.value('retry-after');
    if (raw == null || raw.trim().isEmpty) return null;
    final seconds = int.tryParse(raw.trim());
    if (seconds != null && seconds >= 0) return Duration(seconds: seconds);
    try {
      final date = DateTime.parse(raw);
      final diff = date.difference(DateTime.now().toUtc());
      return diff.isNegative ? Duration.zero : diff;
    } catch (_) {
      return null;
    }
  }
}

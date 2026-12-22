/// Broad category of an error surfaced to the UI layer.
enum AppExceptionKind {
  network,
  timeout,
  unauthorized,
  forbidden,
  notFound,
  conflict,
  validation,
  rateLimited,
  server,
  config,
  unknown,
}

/// Application-level exception with a user-safe message.
///
/// Repositories and data sources translate transport errors into this type so
/// screens never depend on Dio or platform exceptions.
class AppException implements Exception {
  const AppException(
    this.message, {
    this.kind = AppExceptionKind.unknown,
    this.statusCode,
    this.retryAfter,
    this.isRetryable = false,
    this.cause,
  });

  final String message;
  final AppExceptionKind kind;
  final int? statusCode;
  final Duration? retryAfter;
  final bool isRetryable;
  final Object? cause;

  bool get isUnauthorized =>
      kind == AppExceptionKind.unauthorized || statusCode == 401;

  @override
  String toString() => message;
}

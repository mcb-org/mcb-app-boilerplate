import 'package:dio/dio.dart';

import '../utils/uuid.dart';

/// Adds a v4 UUID `x-correlation-id` to every outgoing request.
///
/// `mcb-api-gateway` propagates this header to REST, Kafka and WebSocket tracing.
class CorrelationInterceptor extends Interceptor {
  const CorrelationInterceptor({this.headerName = 'x-correlation-id'});

  final String headerName;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.headers.putIfAbsent(headerName, newCorrelationId);
    handler.next(options);
  }
}

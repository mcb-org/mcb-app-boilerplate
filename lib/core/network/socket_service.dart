import 'dart:async';

import 'package:socket_io_client/socket_io_client.dart' as io;

import '../config/env_config.dart';
import '../utils/uuid.dart';

/// A single real-time event delivered over Socket.IO.
class SocketEvent {
  const SocketEvent(this.name, this.data);

  final String name;
  final dynamic data;

  Map<String, dynamic>? get dataMap {
    final value = data;
    if (value is Map<String, dynamic>) return value;
    if (value is Map) return Map<String, dynamic>.from(value);
    return null;
  }
}

/// Socket.IO connection to `mcb-driver-client` / `mcb-user-client` via the gateway.
///
/// Only the `websocket` transport is enabled so `mcb-api-gateway`'s `upgrade`
/// handler proxies the connection. Authentication uses the access token in the
/// handshake `auth.token` (the servers also accept `Authorization: Bearer`).
/// The connection is recreated after token rotation so reconnects use the new
/// token instead of failing gateway validation with an expired one.
class SocketService {
  SocketService({required EnvConfig env, this.events = const []})
      : _env = env;

  final EnvConfig _env;

  /// Event names forwarded from the socket to [stream]. Keeping the list
  /// explicit makes the real-time contract of each app easy to read and test.
  final List<String> events;

  io.Socket? _socket;
  final StreamController<SocketEvent> _controller =
      StreamController<SocketEvent>.broadcast();
  final StreamController<bool> _connectionController =
      StreamController<bool>.broadcast();

  Stream<SocketEvent> get stream => _controller.stream;
  Stream<bool> get connectionStream => _connectionController.stream;
  bool get isConnected => _socket?.connected == true;

  /// Events scoped to one socket event name.
  Stream<dynamic> on(String eventName) =>
      _controller.stream.where((event) => event.name == eventName).map((e) => e.data);

  /// Connects (or reconnects with a fresh token) if a token is available.
  void connect({required String token}) {
    if (token.isEmpty) return;
    disconnect();

    final socket = io.io(
      _env.gatewayWsUrl,
      io.OptionBuilder()
          .setTransports(const ['websocket'])
          .setPath(_env.socketPath)
          .setAuth({'token': token})
          .setExtraHeaders({'x-correlation-id': _correlationHeader()})
          .enableForceNew()
          .enableReconnection()
          .setReconnectionAttempts(8)
          .setReconnectionDelay(1000)
          .setReconnectionDelayMax(10000)
          .setRandomizationFactor(0.5)
          .disableAutoConnect()
          .build(),
    );

    socket.onConnect((_) => _connectionController.add(true));
    socket.onDisconnect((_) => _connectionController.add(false));
    socket.onConnectError((_) => _connectionController.add(false));
    socket.onError((_) => _connectionController.add(false));

    socket.onAny((event, data) {
      final name = event.toString();
      if (events.isEmpty || events.contains(name)) {
        _controller.add(SocketEvent(name, data));
      }
    });

    _socket = socket;
    socket.connect();
  }

  /// Pushes a rotated access token to the existing socket, reconnecting only if
  /// the connection was dropped.
  void updateAuthToken(String token) {
    if (token.isEmpty) return;
    final socket = _socket;
    if (socket == null) return;
    // socket_io_client reads `auth` from the Manager options at reconnect time.
    socket.auth = {'token': token};
    if (!socket.connected) {
      socket.connect();
    }
  }

  void disconnect() {
    final socket = _socket;
    _socket = null;
    if (socket != null) {
      socket.offAny();
      socket.dispose();
    }
    if (!_connectionController.isClosed) {
      _connectionController.add(false);
    }
  }

  Future<void> dispose() async {
    disconnect();
    await _controller.close();
    await _connectionController.close();
  }

  String _correlationHeader() => newCorrelationId();
}

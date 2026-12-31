import 'app_flavor.dart';
import 'app_role.dart';

/// Thrown when required compile-time configuration is missing or malformed.
class EnvConfigException implements Exception {
  const EnvConfigException(this.message);

  final String message;

  @override
  String toString() => 'EnvConfigException: $message';
}

/// Validated runtime configuration, supplied with `--dart-define-from-file=.env`.
///
/// There is deliberately no fallback URL or prefix in Dart code. Missing values
/// fail fast at boot instead of quietly sending traffic to the wrong service.
class EnvConfig {
  const EnvConfig({
    required this.appRole,
    required this.appFlavor,
    required this.gatewayBaseUrl,
    required this.gatewayWsUrl,
    required this.clientApiPrefix,
    this.requestTimeout = const Duration(seconds: 20),
    this.connectTimeout = const Duration(seconds: 15),
  });

  /// Shared authentication endpoints live on the gateway at `/api/v1/auth/*`.
  static const String authApiPrefix = '/api/v1/auth';

  final AppRole appRole;
  final AppFlavor appFlavor;
  final String gatewayBaseUrl;
  final String gatewayWsUrl;
  final String clientApiPrefix;
  final Duration requestTimeout;
  final Duration connectTimeout;

  /// Reads the compile-time environment and validates every required key.
  factory EnvConfig.load() {
    const appRole = String.fromEnvironment('APP_ROLE');
    const appFlavor = String.fromEnvironment('APP_FLAVOR', defaultValue: 'dev');
    const gatewayBaseUrl = String.fromEnvironment('GATEWAY_BASE_URL');
    const gatewayWsUrl = String.fromEnvironment('GATEWAY_WS_URL');
    const clientApiPrefix = String.fromEnvironment('CLIENT_API_PREFIX');

    return EnvConfig.fromValues(
      appRole: appRole,
      appFlavor: appFlavor,
      gatewayBaseUrl: gatewayBaseUrl,
      gatewayWsUrl: gatewayWsUrl,
      clientApiPrefix: clientApiPrefix,
    );
  }

  /// Pure constructor used by tests and by [EnvConfig.load].
  factory EnvConfig.fromValues({
    required String appRole,
    String appFlavor = 'dev',
    required String gatewayBaseUrl,
    required String gatewayWsUrl,
    required String clientApiPrefix,
  }) {
    final missing = <String>[];
    if (appRole.trim().isEmpty) missing.add('APP_ROLE');
    if (gatewayBaseUrl.trim().isEmpty) missing.add('GATEWAY_BASE_URL');
    if (gatewayWsUrl.trim().isEmpty) missing.add('GATEWAY_WS_URL');
    if (clientApiPrefix.trim().isEmpty) missing.add('CLIENT_API_PREFIX');

    if (missing.isNotEmpty) {
      throw EnvConfigException(
        'Missing required configuration: ${missing.join(', ')}. '
        'Copy .env.example to .env, fill it in, and run with '
        '`flutter run --dart-define-from-file=.env`.',
      );
    }

    final parsedRole = AppRole.tryParse(appRole);
    if (parsedRole == null) {
      throw EnvConfigException(
        'APP_ROLE must be one of: ${AppRole.values.map((r) => r.wireValue).join(', ')} '
        '(got "$appRole").',
      );
    }

    final baseUrl = _normalizeUrl(
      gatewayBaseUrl,
      key: 'GATEWAY_BASE_URL',
      allowedSchemes: const ['http', 'https'],
    );
    final wsUrl = _normalizeUrl(
      gatewayWsUrl,
      key: 'GATEWAY_WS_URL',
      allowedSchemes: const ['http', 'https', 'ws', 'wss'],
    );
    final prefix = _normalizePrefix(clientApiPrefix);

    return EnvConfig(
      appRole: parsedRole,
      appFlavor: AppFlavor.parse(appFlavor),
      gatewayBaseUrl: baseUrl,
      gatewayWsUrl: wsUrl,
      clientApiPrefix: prefix,
    );
  }

  /// Builds an API path under this app's own backend client prefix.
  String clientPath(String path) =>
      '$clientApiPrefix${_withLeadingSlash(path)}';

  /// Builds a path under the shared auth prefix (`/api/v1/auth`).
  String authPath(String path) => '$authApiPrefix${_withLeadingSlash(path)}';

  /// Socket.IO endpoint path served through the gateway.
  String get socketPath => '$clientApiPrefix/socket.io';

  static String _withLeadingSlash(String path) {
    final trimmed = path.trim();
    if (trimmed.isEmpty) return '';
    return trimmed.startsWith('/') ? trimmed : '/$trimmed';
  }

  static String _normalizeUrl(
    String raw, {
    required String key,
    required List<String> allowedSchemes,
  }) {
    final value = raw.trim().replaceFirst(RegExp(r'/+$'), '');
    final uri = Uri.tryParse(value);
    if (uri == null ||
        !uri.hasScheme ||
        !allowedSchemes.contains(uri.scheme.toLowerCase()) ||
        uri.host.isEmpty) {
      throw EnvConfigException(
        '$key must be an absolute URL using ${allowedSchemes.join(' or ')} '
        '(got "$raw").',
      );
    }
    if (uri.hasQuery || uri.hasFragment) {
      throw EnvConfigException('$key must not include a query or fragment.');
    }
    return value;
  }

  static String _normalizePrefix(String raw) {
    var value = raw.trim();
    while (value.endsWith('/')) {
      value = value.substring(0, value.length - 1);
    }
    if (!value.startsWith('/')) {
      value = '/$value';
    }
    if (value == '/' || value.contains(' ') || !value.startsWith('/api/')) {
      throw EnvConfigException(
        'CLIENT_API_PREFIX must look like /api/v1/user or /api/v1/driver '
        '(got "$raw").',
      );
    }
    return value;
  }
}

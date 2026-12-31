import 'dart:convert';

/// Non-sensitive JWT claims decoded locally on the client.
///
/// The signature is verified by `mcb-api-gateway`, `mcb-shared-auth` and the
/// upstream client. The mobile app only decodes the payload to:
///  * reject a token whose `role` does not match this persona app, and
///  * scope local caches by `tenantId` and user id (`sub`).
class JwtPayload {
  const JwtPayload({
    this.sub,
    this.email,
    this.name,
    this.role,
    this.tenantId,
    this.exp,
  });

  final String? sub;
  final String? email;
  final String? name;
  final String? role;
  final String? tenantId;
  final DateTime? exp;

  bool get isExpired =>
      exp != null &&
      DateTime.now().toUtc().isAfter(
        exp!.subtract(const Duration(seconds: 15)),
      );

  /// Decodes the payload segment of a JWT. Returns null when malformed.
  static JwtPayload? tryDecode(String token) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return null;
      final normalized = base64Url.normalize(parts[1]);
      final decoded = utf8.decode(base64Url.decode(normalized));
      final json = jsonDecode(decoded);
      if (json is! Map<String, dynamic>) return null;
      final expValue = json['exp'];
      return JwtPayload(
        sub: _asString(json['sub']),
        email: _asString(json['email']),
        name: _asString(json['name']),
        role: _asString(json['role']),
        tenantId: _asString(json['tenantId']),
        exp: expValue is num
            ? DateTime.fromMillisecondsSinceEpoch(
                expValue.toInt() * 1000,
                isUtc: true,
              )
            : null,
      );
    } catch (_) {
      return null;
    }
  }

  static String? _asString(Object? value) =>
      value is String && value.isNotEmpty ? value : null;
}

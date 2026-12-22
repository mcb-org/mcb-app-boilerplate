import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mcb_app_boilerplate/core/utils/jwt_payload.dart';

String fakeJwt(Map<String, dynamic> payload) {
  final header = base64Url.encode(utf8.encode('{"alg":"HS256","typ":"JWT"}'));
  final body = base64Url.encode(utf8.encode(jsonEncode(payload)));
  return '$header.$body.signature';
}

void main() {
  group('JwtPayload.tryDecode', () {
    test('reads non-sensitive claims', () {
      final token = fakeJwt({
        'sub': 'user-1',
        'role': 'DRIVER',
        'tenantId': 'tenant-1',
        'email': 'driver@example.com',
        'exp': DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000 + 3600,
      });

      final payload = JwtPayload.tryDecode(token)!;
      expect(payload.sub, 'user-1');
      expect(payload.role, 'DRIVER');
      expect(payload.tenantId, 'tenant-1');
      expect(payload.email, 'driver@example.com');
      expect(payload.isExpired, isFalse);
    });

    test('returns null for malformed tokens', () {
      expect(JwtPayload.tryDecode('not-a-jwt'), isNull);
      expect(JwtPayload.tryDecode('a.b.c'), isNull);
    });
  });
}

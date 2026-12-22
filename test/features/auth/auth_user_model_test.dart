import 'package:flutter_test/flutter_test.dart';
import 'package:mcb_app_boilerplate/features/auth/data/models/auth_user_model.dart';
import 'package:mcb_app_boilerplate/features/auth/data/models/auth_tokens_model.dart';

void main() {
  test('AuthUserModel parses the auth service payload', () {
    final user = AuthUserModel.fromJson({
      'id': 'u1',
      'email': 'patient@example.com',
      'name': 'Rahim',
      'phone': '01712345678',
      'role': 'USER',
      'status': 'ACTIVE',
      'tenantId': null,
      'phoneVerified': true,
      'createdAt': '2026-01-02T03:04:05.000Z',
    });

    expect(user.id, 'u1');
    expect(user.role, 'USER');
    expect(user.phoneVerified, isTrue);
    expect(user.displayName, 'Rahim');

    final roundTrip = AuthUserModel.fromJson(AuthUserModel.toJson(user));
    expect(roundTrip.id, user.id);
    expect(roundTrip.tenantId, isNull);
  });

  test('AuthTokensModel rejects incomplete token payloads', () {
    expect(
      () => AuthTokensModel.fromJson({'accessToken': 'only'}),
      throwsFormatException,
    );
  });
}

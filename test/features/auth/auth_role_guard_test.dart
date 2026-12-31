import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mcb_app_boilerplate/core/config/app_flavor.dart';
import 'package:mcb_app_boilerplate/core/config/app_role.dart';
import 'package:mcb_app_boilerplate/core/config/env_config.dart';
import 'package:mcb_app_boilerplate/core/error/app_exception.dart';
import 'package:mcb_app_boilerplate/core/network/api_client.dart';
import 'package:mcb_app_boilerplate/core/services/local_cache_service.dart';
import 'package:mcb_app_boilerplate/core/services/secure_storage_service.dart';
import 'package:mcb_app_boilerplate/core/services/session_manager.dart';
import 'package:mcb_app_boilerplate/features/auth/data/datasources/auth_remote_data_source.dart';
import 'package:mcb_app_boilerplate/features/auth/data/models/auth_tokens_model.dart';
import 'package:mcb_app_boilerplate/features/auth/data/models/auth_user_model.dart';
import 'package:mcb_app_boilerplate/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:mcb_app_boilerplate/features/auth/domain/entities/auth_tokens.dart';
import 'package:mcb_app_boilerplate/features/auth/domain/entities/auth_user.dart';

String _fakeJwt(Map<String, dynamic> payload) {
  final header = base64Url.encode(utf8.encode('{"alg":"HS256","typ":"JWT"}'));
  final body = base64Url.encode(utf8.encode(jsonEncode(payload)));
  return '$header.$body.signature';
}

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.body);

  final Map<String, dynamic> body;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromString(
      jsonEncode(body),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _MemorySecureStorage extends SecureStorageService {
  AuthTokens? _tokens;
  AuthUser? _user;

  @override
  Future<AuthTokens?> readTokens() async => _tokens;

  @override
  Future<void> writeTokens(AuthTokens tokens) async => _tokens = tokens;

  @override
  Future<AuthUser?> readUser() async => _user;

  @override
  Future<void> writeUser(AuthUser user) async => _user = user;

  @override
  Future<void> clearSession() async {
    _tokens = null;
    _user = null;
  }

  @override
  Future<void> clearAll() => clearSession();
}

Map<String, dynamic> _loginResponse({
  required String userRole,
  required Map<String, dynamic> tokenPayload,
  String? userId,
}) {
  return {
    'user': {
      'id': userId ?? tokenPayload['sub'] ?? 'user-1',
      'email': 'person@example.com',
      'name': 'Test Person',
      'role': userRole,
      'status': 'ACTIVE',
      'tenantId': 'tenant-1',
    },
    'tokens': {
      'accessToken': _fakeJwt(tokenPayload),
      'refreshToken': 'refresh-token-1',
    },
  };
}

AuthRepositoryImpl _buildRepository(Map<String, dynamic> response) {
  const env = EnvConfig(
    appRole: AppRole.driver,
    appFlavor: AppFlavor.dev,
    gatewayBaseUrl: 'http://localhost:8000',
    gatewayWsUrl: 'ws://localhost:8000',
    clientApiPrefix: '/api/v1/driver',
  );
  final storage = _MemorySecureStorage();
  final sessionManager = SessionManager(storage);
  final apiClient = ApiClient(env: env, sessionManager: sessionManager);
  apiClient.raw.httpClientAdapter = _FakeAdapter(response);

  return AuthRepositoryImpl(
    remoteDataSource: AuthRemoteDataSource(apiClient),
    sessionManager: sessionManager,
    cacheService: LocalCacheService(storage),
    expectedRole: env.appRole,
  );
}

void main() {
  group('AuthRepositoryImpl role guard', () {
    test('accepts a DRIVER session inside the driver app', () async {
      final repository = _buildRepository(
        _loginResponse(
          userRole: 'DRIVER',
          tokenPayload: {
            'sub': 'driver-1',
            'role': 'DRIVER',
            'tenantId': 'tenant-1',
          },
        ),
      );

      final session = await repository.loginWithPassword(
        email: 'driver@example.com',
        password: 'Password123!',
      );

      expect(session.user.id, 'driver-1');
      expect(session.user.role, 'DRIVER');
    });

    test('rejects a token for the wrong persona role', () async {
      final repository = _buildRepository(
        _loginResponse(
          userRole: 'DRIVER',
          tokenPayload: {
            'sub': 'driver-1',
            'role': 'USER',
            'tenantId': 'tenant-1',
          },
        ),
      );

      await expectLater(
        repository.loginWithPassword(
          email: 'driver@example.com',
          password: 'Password123!',
        ),
        throwsA(
          isA<AppException>()
              .having((e) => e.kind, 'kind', AppExceptionKind.forbidden)
              .having(
                (e) => e.message,
                'message',
                contains('not allowed in this app'),
              ),
        ),
      );
    });

    test('rejects a token whose subject differs from the user', () async {
      final repository = _buildRepository(
        _loginResponse(
          userRole: 'DRIVER',
          userId: 'driver-1',
          tokenPayload: {
            'sub': 'someone-else',
            'role': 'DRIVER',
            'tenantId': 'tenant-1',
          },
        ),
      );

      await expectLater(
        repository.loginWithPassword(
          email: 'driver@example.com',
          password: 'Password123!',
        ),
        throwsA(
          isA<AppException>()
              .having((e) => e.kind, 'kind', AppExceptionKind.unauthorized)
              .having(
                (e) => e.message,
                'message',
                contains('different account'),
              ),
        ),
      );
    });
  });

  test('AuthUserModel serialization matches AuthTokensModel expectations', () {
    final user = AuthUser(id: 'u1', role: 'DRIVER');
    expect(AuthUserModel.fromJson(AuthUserModel.toJson(user)).role, 'DRIVER');
    const tokens = AuthTokens(accessToken: 'a', refreshToken: 'r');
    expect(AuthTokensModel.toJson(tokens)['accessToken'], 'a');
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:mcb_app_boilerplate/core/config/app_flavor.dart';
import 'package:mcb_app_boilerplate/core/config/app_role.dart';
import 'package:mcb_app_boilerplate/core/config/env_config.dart';

void main() {
  group('EnvConfig', () {
    test('validates and normalizes configuration', () {
      final env = EnvConfig.fromValues(
        appRole: 'DRIVER',
        appFlavor: 'staging',
        gatewayBaseUrl: 'http://10.0.2.2:8000/',
        gatewayWsUrl: 'http://10.0.2.2:8000/',
        clientApiPrefix: '/api/v1/driver/',
      );

      expect(env.appRole, AppRole.driver);
      expect(env.appFlavor, AppFlavor.staging);
      expect(env.gatewayBaseUrl, 'http://10.0.2.2:8000');
      expect(env.clientApiPrefix, '/api/v1/driver');
      expect(env.clientPath('trips'), '/api/v1/driver/trips');
      expect(env.authPath('/login'), '/api/v1/auth/login');
      expect(env.socketPath, '/api/v1/driver/socket.io');
    });

    test('lists every missing required key', () {
      expect(
        () => EnvConfig.fromValues(
          appRole: '',
          gatewayBaseUrl: '',
          gatewayWsUrl: '',
          clientApiPrefix: '',
        ),
        throwsA(
          isA<EnvConfigException>().having(
            (error) => error.message,
            'message',
            allOf(
              contains('APP_ROLE'),
              contains('GATEWAY_BASE_URL'),
              contains('GATEWAY_WS_URL'),
              contains('CLIENT_API_PREFIX'),
            ),
          ),
        ),
      );
    });

    test('rejects unsupported role and malformed URLs', () {
      expect(
        () => EnvConfig.fromValues(
          appRole: 'SUPER_ADMIN',
          gatewayBaseUrl: 'http://localhost:8000',
          gatewayWsUrl: 'http://localhost:8000',
          clientApiPrefix: '/api/v1/user',
        ),
        throwsA(isA<EnvConfigException>()),
      );
      expect(
        () => EnvConfig.fromValues(
          appRole: 'USER',
          gatewayBaseUrl: 'ftp://localhost:8000',
          gatewayWsUrl: 'http://localhost:8000',
          clientApiPrefix: '/api/v1/user',
        ),
        throwsA(isA<EnvConfigException>()),
      );
      expect(
        () => EnvConfig.fromValues(
          appRole: 'USER',
          gatewayBaseUrl: 'http://localhost:8000',
          gatewayWsUrl: 'http://localhost:8000',
          clientApiPrefix: 'user',
        ),
        throwsA(isA<EnvConfigException>()),
      );
    });
  });
}

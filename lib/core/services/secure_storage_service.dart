import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../features/auth/data/models/auth_tokens_model.dart';
import '../../features/auth/data/models/auth_user_model.dart';
import '../../features/auth/domain/entities/auth_tokens.dart';
import '../../features/auth/domain/entities/auth_user.dart';

/// Hardware-backed token and session storage.
///
/// Android uses the Keystore-backed encrypted store; iOS/macOS use the Keychain.
/// Nothing in here is cached in plain SharedPreferences.
class SecureStorageService {
  SecureStorageService({FlutterSecureStorage? storage})
    : _storage =
          storage ??
          const FlutterSecureStorage(
            aOptions: AndroidOptions(),
            iOptions: IOSOptions(
              accessibility: KeychainAccessibility.first_unlock_this_device,
            ),
            mOptions: MacOsOptions(
              accessibility: KeychainAccessibility.first_unlock_this_device,
            ),
          );

  final FlutterSecureStorage _storage;

  static const _accessTokenKey = 'mcb_access_token';
  static const _refreshTokenKey = 'mcb_refresh_token';
  static const _userKey = 'mcb_user_json';
  static const _cachePrefix = 'mcb_cache_';

  Future<AuthTokens?> readTokens() async {
    final access = await _storage.read(key: _accessTokenKey);
    final refresh = await _storage.read(key: _refreshTokenKey);
    if (access == null ||
        access.isEmpty ||
        refresh == null ||
        refresh.isEmpty) {
      return null;
    }
    return AuthTokens(accessToken: access, refreshToken: refresh);
  }

  Future<void> writeTokens(AuthTokens tokens) async {
    await _storage.write(key: _accessTokenKey, value: tokens.accessToken);
    await _storage.write(key: _refreshTokenKey, value: tokens.refreshToken);
  }

  Future<AuthUser?> readUser() async {
    final raw = await _storage.read(key: _userKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      return AuthUserModel.fromJson(decoded);
    } catch (_) {
      return null;
    }
  }

  Future<void> writeUser(AuthUser user) async {
    await _storage.write(
      key: _userKey,
      value: jsonEncode(AuthUserModel.toJson(user)),
    );
  }

  Future<String?> readCache(String key) =>
      _storage.read(key: '$_cachePrefix$key');

  Future<void> writeCache(String key, String value) =>
      _storage.write(key: '$_cachePrefix$key', value: value);

  Future<void> deleteCache(String key) =>
      _storage.delete(key: '$_cachePrefix$key');

  Future<void> clearSession() async {
    await _storage.delete(key: _accessTokenKey);
    await _storage.delete(key: _refreshTokenKey);
    await _storage.delete(key: _userKey);
  }

  /// Wipes session data and every scoped cache entry (called on sign-out).
  Future<void> clearAll() async {
    await _storage.deleteAll();
  }

  /// Exposed for tests that need to assert canonical token serialization.
  static Map<String, dynamic> encodeTokens(AuthTokens tokens) =>
      AuthTokensModel.toJson(tokens);
}

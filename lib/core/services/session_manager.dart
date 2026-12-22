import 'package:flutter/foundation.dart';

import '../../features/auth/domain/entities/auth_session.dart';
import '../../features/auth/domain/entities/auth_tokens.dart';
import '../../features/auth/domain/entities/auth_user.dart';
import 'secure_storage_service.dart';

/// Single source of truth for the signed-in session.
///
/// Listeners are notified when the session is restored, replaced, refreshed or
/// cleared. The auth interceptor reads tokens from here and pushes rotated
/// access tokens into the active Socket.IO connection.
class SessionManager extends ChangeNotifier {
  SessionManager(this._storage);

  final SecureStorageService _storage;

  AuthSession? _session;
  bool _restored = false;

  AuthSession? get session => _session;
  bool get isRestored => _restored;
  bool get isAuthenticated => _session != null;

  AuthUser? get user => _session?.user;
  AuthTokens? get tokens => _session?.tokens;
  String? get accessToken => _session?.tokens.accessToken;
  String? get refreshToken => _session?.tokens.refreshToken;

  /// Loads the persisted session from secure storage. Never throws.
  Future<void> restore() async {
    try {
      final tokens = await _storage.readTokens();
      final user = await _storage.readUser();
      if (tokens != null && user != null) {
        _session = AuthSession(user: user, tokens: tokens);
      }
    } catch (_) {
      _session = null;
    } finally {
      _restored = true;
      notifyListeners();
    }
  }

  Future<void> saveSession(AuthSession session) async {
    _session = session;
    await _storage.writeTokens(session.tokens);
    await _storage.writeUser(session.user);
    notifyListeners();
  }

  Future<void> updateTokens(AuthTokens tokens) async {
    final current = _session;
    if (current == null) return;
    _session = current.copyWith(tokens: tokens);
    await _storage.writeTokens(tokens);
    notifyListeners();
  }

  Future<void> updateUser(AuthUser user) async {
    final current = _session;
    if (current == null) return;
    _session = current.copyWith(user: user);
    await _storage.writeUser(user);
    notifyListeners();
  }

  /// Clears the in-memory session and secure-storage session.
  Future<void> clear() async {
    _session = null;
    try {
      await _storage.clearSession();
    } catch (_) {
      // Storage failures must not keep a revoked session alive in memory.
    }
    notifyListeners();
  }

  /// Wipes everything, including scoped caches (used on explicit sign-out).
  Future<void> clearAll() async {
    _session = null;
    try {
      await _storage.clearAll();
    } catch (_) {
      // See clear().
    }
    notifyListeners();
  }
}

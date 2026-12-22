import '../../../../core/config/app_role.dart';
import '../../../../core/error/app_exception.dart';
import '../../../../core/services/local_cache_service.dart';
import '../../../../core/services/session_manager.dart';
import '../../../../core/utils/jwt_payload.dart';
import '../../domain/entities/auth_session.dart';
import '../../domain/entities/auth_user.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/auth_remote_data_source.dart';

/// Implements authentication and enforces this app's persona role.
///
/// `mcb-shared-auth` currently verifies JWT signature/expiry without checking
/// audience or issuer, so the client validates the decoded `role` claim before
/// mounting role-specific navigation. A token for the wrong persona is revoked
/// and storage is cleared instead of waiting for upstream 403s.
class AuthRepositoryImpl implements AuthRepository {
  AuthRepositoryImpl({
    required AuthRemoteDataSource remoteDataSource,
    required SessionManager sessionManager,
    required LocalCacheService cacheService,
    required AppRole expectedRole,
  })  : _remote = remoteDataSource,
        _sessionManager = sessionManager,
        _cacheService = cacheService,
        _expectedRole = expectedRole;

  final AuthRemoteDataSource _remote;
  final SessionManager _sessionManager;
  final LocalCacheService _cacheService;
  final AppRole _expectedRole;

  @override
  Future<AuthSession> loginWithPassword({
    required String email,
    required String password,
  }) async {
    final session = await _remote.login(email: email, password: password);
    _ensureAllowedSession(session);
    await _persist(session);
    return session;
  }

  @override
  Future<AuthSession> register({
    required String email,
    required String password,
    String? name,
    String? phone,
  }) async {
    final session = await _remote.register(
      email: email,
      password: password,
      name: name,
      phone: phone,
    );
    _ensureAllowedSession(session);
    await _persist(session);
    return session;
  }

  @override
  Future<void> requestLoginCode({required String phone}) {
    return _remote.requestLoginCode(phone: phone);
  }

  @override
  Future<AuthSession> verifyLoginCode({
    required String phone,
    required String code,
    String? name,
  }) async {
    final session = await _remote.verifyLoginCode(
      phone: phone,
      code: code,
      name: name,
    );
    _ensureAllowedSession(session);
    await _persist(session);
    return session;
  }

  @override
  Future<AuthUser> fetchMe() async {
    final user = await _remote.fetchMe();
    _ensureAllowedUser(user);
    return user;
  }

  @override
  Future<AuthSession?> restoreSession() async {
    await _sessionManager.restore();
    final cached = _sessionManager.session;
    if (cached == null) return null;

    if (!_isAllowedSession(cached)) {
      await _revokeLocalSession();
      return null;
    }

    try {
      final user = await _remote.fetchMe();
      _ensureAllowedUser(user);
      final tokens = _sessionManager.tokens ?? cached.tokens;
      final refreshed = AuthSession(user: user, tokens: tokens);
      await _persist(refreshed);
      return refreshed;
    } on AppException catch (error) {
      if (error.isUnauthorized || error.kind == AppExceptionKind.forbidden) {
        await _revokeLocalSession();
        return null;
      }
      // Offline / upstream outage: keep the locally verified session so field
      // apps still open; the first API call will refresh or revoke as needed.
      _scopeCache(cached.user);
      return cached;
    } catch (_) {
      _scopeCache(cached.user);
      return cached;
    }
  }

  @override
  Future<void> logout() async {
    try {
      if (_sessionManager.isAuthenticated) {
        await _remote.logout();
      }
    } catch (_) {
      // Logout must always clear local state even if the network is down.
    } finally {
      await _revokeLocalSession();
    }
  }

  Future<void> _persist(AuthSession session) async {
    await _sessionManager.saveSession(session);
    _scopeCache(session.user);
  }

  void _scopeCache(AuthUser user) {
    _cacheService.setScope(userId: user.id, tenantId: user.tenantId);
  }

  Future<void> _revokeLocalSession() async {
    _cacheService.clearScope();
    await _sessionManager.clearAll();
  }

  void _ensureAllowedSession(AuthSession session) {
    _ensureAllowedUser(session.user);
    final payload = JwtPayload.tryDecode(session.tokens.accessToken);
    if (payload == null) {
      throw const AppException(
        'The server returned an unreadable access token.',
        kind: AppExceptionKind.unauthorized,
      );
    }
    final tokenRole = payload.role;
    if (tokenRole != null && !_matchesRole(tokenRole)) {
      throw const AppException(
        'This account is not allowed in this app.',
        kind: AppExceptionKind.forbidden,
      );
    }
    if (payload.sub != null && payload.sub != session.user.id) {
      throw const AppException(
        'The server returned a token for a different account.',
        kind: AppExceptionKind.unauthorized,
      );
    }
  }

  bool _isAllowedSession(AuthSession session) {
    if (!session.user.hasRole(_expectedRole.wireValue)) return false;
    final payload = JwtPayload.tryDecode(session.tokens.accessToken);
    if (payload == null) return false;
    final tokenRole = payload.role;
    if (tokenRole != null && !_matchesRole(tokenRole)) return false;
    if (payload.sub != null && payload.sub != session.user.id) return false;
    return true;
  }

  void _ensureAllowedUser(AuthUser user) {
    if (!user.hasRole(_expectedRole.wireValue)) {
      throw AppException(
        'This account is not allowed in this app. '
        'Please use the ${_expectedRole.wireValue.toLowerCase()} app.',
        kind: AppExceptionKind.forbidden,
      );
    }
  }

  bool _matchesRole(String role) =>
      role.toUpperCase() == _expectedRole.wireValue;
}

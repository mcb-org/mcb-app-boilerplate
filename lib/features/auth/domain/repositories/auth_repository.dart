import '../entities/auth_session.dart';
import '../entities/auth_user.dart';

/// Domain contract for authentication.
///
/// Implementations live in `data/`; screens and controllers only depend on this
/// interface. Role enforcement for the persona app happens inside the
/// implementation before any session is stored.
abstract class AuthRepository {
  Future<AuthSession> loginWithPassword({
    required String email,
    required String password,
  });

  Future<AuthSession> register({
    required String email,
    required String password,
    String? name,
    String? phone,
  });

  Future<void> requestLoginCode({required String phone});

  Future<AuthSession> verifyLoginCode({
    required String phone,
    required String code,
    String? name,
  });

  Future<AuthUser> fetchMe();

  /// Returns the restored session, or null when there is no valid session.
  Future<AuthSession?> restoreSession();

  Future<void> logout();
}

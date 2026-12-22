import '../entities/auth_session.dart';
import '../entities/auth_user.dart';
import '../repositories/auth_repository.dart';

/// Thin domain facade used by [AuthController].
///
/// Keeping this layer in front of the repository gives business rules (role
/// enforcement, input normalization) a home that has no Flutter dependency.
class AuthUseCases {
  const AuthUseCases(this._repository);

  final AuthRepository _repository;

  Future<AuthSession> loginWithPassword({
    required String email,
    required String password,
  }) {
    return _repository.loginWithPassword(
      email: email.trim().toLowerCase(),
      password: password,
    );
  }

  Future<AuthSession> register({
    required String email,
    required String password,
    String? name,
    String? phone,
  }) {
    return _repository.register(
      email: email.trim().toLowerCase(),
      password: password,
      name: _blankToNull(name),
      phone: _blankToNull(phone),
    );
  }

  Future<void> requestLoginCode({required String phone}) {
    return _repository.requestLoginCode(phone: phone.trim());
  }

  Future<AuthSession> verifyLoginCode({
    required String phone,
    required String code,
    String? name,
  }) {
    return _repository.verifyLoginCode(
      phone: phone.trim(),
      code: code.trim(),
      name: _blankToNull(name),
    );
  }

  Future<AuthUser> fetchMe() => _repository.fetchMe();

  Future<AuthSession?> restoreSession() => _repository.restoreSession();

  Future<void> logout() => _repository.logout();

  static String? _blankToNull(String? value) {
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }
}

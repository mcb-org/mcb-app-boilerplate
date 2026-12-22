import 'auth_tokens.dart';
import 'auth_user.dart';

/// Complete signed-in state: the account profile plus its token pair.
class AuthSession {
  const AuthSession({required this.user, required this.tokens});

  final AuthUser user;
  final AuthTokens tokens;

  AuthSession copyWith({AuthUser? user, AuthTokens? tokens}) {
    return AuthSession(
      user: user ?? this.user,
      tokens: tokens ?? this.tokens,
    );
  }
}

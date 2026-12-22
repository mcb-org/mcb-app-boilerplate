import 'package:flutter/material.dart';

import '../features/auth/domain/entities/auth_user.dart';
import '../features/auth/presentation/controllers/auth_controller.dart';
import '../features/auth/presentation/screens/login_screen.dart';
import '../features/auth/presentation/screens/splash_screen.dart';
import 'app_dependencies.dart';
import 'app_scope.dart';

/// Mounts the signed-in tree only after session restore and role validation.
class AuthGate extends StatelessWidget {
  const AuthGate({
    super.key,
    required this.authenticatedBuilder,
  });

  final Widget Function(BuildContext context, AuthUser user) authenticatedBuilder;

  @override
  Widget build(BuildContext context) {
    final AppDependencies deps = AppScope.of(context);
    final AuthController auth = deps.authController;

    return ListenableBuilder(
      listenable: auth,
      builder: (context, _) {
        switch (auth.status) {
          case AuthStatus.initializing:
            return const SplashScreen();
          case AuthStatus.unauthenticated:
            return const LoginScreen();
          case AuthStatus.authenticated:
            final user = auth.user;
            if (user == null) return const LoginScreen();
            return authenticatedBuilder(context, user);
        }
      },
    );
  }
}

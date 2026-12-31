import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';
import '../features/home/presentation/screens/home_screen.dart';
import 'app_dependencies.dart';
import 'app_scope.dart';
import 'auth_gate.dart';

/// Root widget for the boilerplate app.
class McbApp extends StatefulWidget {
  const McbApp({super.key, required this.dependencies});

  final AppDependencies dependencies;

  @override
  State<McbApp> createState() => _McbAppState();
}

class _McbAppState extends State<McbApp> {
  @override
  void initState() {
    super.initState();
    unawaited(widget.dependencies.authController.initialize());
  }

  @override
  void dispose() {
    unawaited(widget.dependencies.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      dependencies: widget.dependencies,
      child: MaterialApp(
        title: 'Medi Car BD',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: ThemeMode.system,
        home: AuthGate(
          authenticatedBuilder: (context, user) => HomeScreen(user: user),
        ),
      ),
    );
  }
}

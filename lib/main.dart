import 'package:flutter/material.dart';

import 'app/app_dependencies.dart';
import 'app/boot_error_app.dart';
import 'app/mcb_app.dart';
import 'core/config/env_config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    final env = EnvConfig.load();
    final dependencies = await AppDependencies.create(env: env);
    runApp(McbApp(dependencies: dependencies));
  } on EnvConfigException catch (error) {
    runApp(BootErrorApp(message: error.message));
  } catch (error) {
    runApp(
      BootErrorApp(
        message: 'The app could not start: $error',
      ),
    );
  }
}

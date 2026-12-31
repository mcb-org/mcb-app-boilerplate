import 'package:material_ui/material_ui.dart';

/// Shown when the app cannot boot because required configuration is missing.
///
/// There is no fallback URL; the app refuses to run with an incomplete `.env`.
class BootErrorApp extends StatelessWidget {
  const BootErrorApp({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(useMaterial3: true),
      home: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.settings_applications_outlined, size: 64),
                const SizedBox(height: 16),
                const Text(
                  'App configuration required',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                Text(message, textAlign: TextAlign.center),
                const SizedBox(height: 16),
                const Text(
                  'Copy .env.example to .env, fill in the values, then run:\n'
                  'flutter run --dart-define-from-file=.env',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

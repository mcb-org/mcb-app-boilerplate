import 'package:material_ui/material_ui.dart';

import '../../../../app/app_scope.dart';
import '../../../../shared/widgets/app_form_fields.dart';
import '../controllers/auth_controller.dart';

/// Phone OTP sign-in for `USER` accounts (`mcb-user-app` only).
///
/// New numbers become a plain `USER` account after the code is verified.
class OtpLoginScreen extends StatefulWidget {
  const OtpLoginScreen({super.key});

  @override
  State<OtpLoginScreen> createState() => _OtpLoginScreenState();
}

class _OtpLoginScreenState extends State<OtpLoginScreen> {
  final _phoneController = TextEditingController();
  final _codeController = TextEditingController();
  final _nameController = TextEditingController();
  bool _codeSent = false;

  @override
  void dispose() {
    _phoneController.dispose();
    _codeController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _requestCode(AuthController auth) async {
    final phone = _phoneController.text.trim();
    if (phone.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a valid phone number')),
      );
      return;
    }
    final sent = await auth.requestLoginCode(phone: phone);
    if (sent && mounted) {
      setState(() => _codeSent = true);
    }
  }

  Future<void> _verify(AuthController auth) async {
    final success = await auth.verifyLoginCode(
      phone: _phoneController.text,
      code: _codeController.text,
      name: _nameController.text,
    );
    if (success && mounted) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = AppScope.of(context).authController;
    return Scaffold(
      appBar: AppBar(title: const Text('Phone OTP sign in')),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: auth,
          builder: (context, _) {
            return SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (auth.errorMessage != null) ...[
                        Text(
                          auth.errorMessage!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      AppTextField(
                        controller: _phoneController,
                        label: 'Phone number',
                        hint: '01XXXXXXXXX',
                        keyboardType: TextInputType.phone,
                        enabled: !_codeSent,
                      ),
                      const SizedBox(height: 12),
                      if (!_codeSent)
                        FilledButton(
                          onPressed: auth.busy
                              ? null
                              : () => _requestCode(auth),
                          child: const Text('Send code'),
                        )
                      else ...[
                        AppTextField(
                          controller: _codeController,
                          label: '6-digit code',
                          keyboardType: TextInputType.number,
                        ),
                        const SizedBox(height: 12),
                        AppTextField(
                          controller: _nameController,
                          label: 'Your name (new accounts)',
                        ),
                        const SizedBox(height: 20),
                        FilledButton(
                          onPressed: auth.busy ? null : () => _verify(auth),
                          child: const Text('Verify and continue'),
                        ),
                        TextButton(
                          onPressed: auth.busy
                              ? null
                              : () => setState(() => _codeSent = false),
                          child: const Text('Change phone number'),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../../../../app/app_scope.dart';
import '../../../auth/domain/entities/auth_user.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';

/// Placeholder signed-in screen for the boilerplate.
///
/// Persona apps replace this with their own navigation shell while keeping the
/// same auth gate and dependency wiring.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.user});

  final AuthUser user;

  @override
  Widget build(BuildContext context) {
    final deps = AppScope.of(context);
    final AuthController auth = deps.authController;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Medi Car BD'),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            onPressed: auth.busy ? null : () => auth.logout(),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Welcome, ${user.displayName}',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  _InfoRow(label: 'Role', value: user.role),
                  if (user.email != null)
                    _InfoRow(label: 'Email', value: user.email!),
                  if (user.phone != null)
                    _InfoRow(label: 'Phone', value: user.phone!),
                  _InfoRow(
                    label: 'Tenant',
                    value: user.tenantId ?? 'No tenant',
                  ),
                  _InfoRow(
                    label: 'App role',
                    value: deps.env.appRole.wireValue,
                  ),
                  _InfoRow(
                    label: 'Gateway',
                    value: deps.env.gatewayBaseUrl,
                  ),
                  _InfoRow(
                    label: 'Client prefix',
                    value: deps.env.clientApiPrefix,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Add your first feature',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Create lib/features/<name>/ with domain/, data/ and '
                    'presentation/ folders, then wire its repository in '
                    'AppDependencies and mount it from this screen.',
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}

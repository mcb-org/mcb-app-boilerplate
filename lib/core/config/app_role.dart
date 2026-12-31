/// Roles a Medi Car BD mobile app can run as.
///
/// Each persona app only accepts the role configured for it. A token whose
/// `role` claim does not match is rejected client-side (see `AuthRepositoryImpl`).
enum AppRole {
  user('USER'),
  driver('DRIVER');

  const AppRole(this.wireValue);

  /// Value used by `mcb-auth-service` and `mcb-shared-auth`.
  final String wireValue;

  static AppRole? tryParse(String? value) {
    final normalized = value?.trim().toUpperCase();
    for (final role in AppRole.values) {
      if (role.wireValue == normalized) return role;
    }
    return null;
  }

  static AppRole parse(String value) {
    final role = tryParse(value);
    if (role == null) {
      throw ArgumentError(
        'Unsupported APP_ROLE "$value". Expected USER or DRIVER.',
      );
    }
    return role;
  }
}

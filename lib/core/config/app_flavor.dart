/// Build flavor; controls non-security presentation behavior only.
///
/// Never use a flavor to pick a backend URL. URLs always come from
/// `GATEWAY_BASE_URL` / `GATEWAY_WS_URL` so a misbuilt release cannot silently
/// point at a test environment.
enum AppFlavor {
  dev('dev'),
  staging('staging'),
  production('production');

  const AppFlavor(this.wireValue);

  final String wireValue;

  static AppFlavor parse(String? value) {
    final normalized = value?.trim().toLowerCase();
    for (final flavor in AppFlavor.values) {
      if (flavor.wireValue == normalized) return flavor;
    }
    return AppFlavor.dev;
  }

  bool get isProduction => this == AppFlavor.production;
}

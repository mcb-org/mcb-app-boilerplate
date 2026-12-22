/// Auth endpoints on `mcb-api-gateway` -> `mcb-auth-service`.
///
/// These are shared by every persona app; clients proxy the same paths under
/// `/api/v1/<module>/auth/*` too. The mobile apps use the shared prefix so a
/// presentation project never reaches another module's prefix.
class AuthEndpoints {
  const AuthEndpoints._();

  static const String base = '/api/v1/auth';
  static const String login = '$base/login';
  static const String register = '$base/register';
  static const String refresh = '$base/refresh';
  static const String logout = '$base/logout';
  static const String me = '$base/me';
  static const String forgotPassword = '$base/forgot-password';
  static const String resetPassword = '$base/reset-password';
  static const String changePassword = '$base/change-password';
  static const String requestOtp = '$base/otp/request';
  static const String verifyOtp = '$base/otp/verify';
  static const String requestPhoneVerification = '$base/phone/request';
  static const String verifyPhone = '$base/phone/verify';

  /// Paths that must never carry a stale `Authorization` header.
  static const List<String> publicPaths = [
    login,
    register,
    refresh,
    forgotPassword,
    resetPassword,
    requestOtp,
    verifyOtp,
  ];

  static bool isPublicPath(String path) {
    for (final publicPath in publicPaths) {
      if (path == publicPath || path.startsWith('$publicPath?')) return true;
    }
    return false;
  }
}

/// Endpoints relative to `CLIENT_API_PREFIX` for the user app.
/// Kept here as documentation/template for persona-specific endpoint classes.
class UserApiPaths {
  const UserApiPaths._();

  static const String profile = '/profile';
  static const String bookings = '/bookings';
  static const String trips = '/trips';
  static const String payments = '/payments';
  static const String notifications = '/notifications';
  static const String media = '/media';

  static String booking(String id) => '$bookings/$id';
  static String cancelBooking(String id) => '$bookings/$id/cancel';
  static String trip(String id) => '$trips/$id';
  static String markNotificationRead(String id) => '$notifications/$id/read';
}

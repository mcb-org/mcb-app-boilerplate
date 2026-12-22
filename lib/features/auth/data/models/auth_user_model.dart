import '../../domain/entities/auth_user.dart';

/// JSON mapping for the auth service's sanitized user object.
class AuthUserModel {
  const AuthUserModel._();

  static AuthUser fromJson(Map<String, dynamic> json) {
    final id = json['id']?.toString() ?? '';
    if (id.isEmpty) {
      throw const FormatException('User payload is missing id');
    }
    return AuthUser(
      id: id,
      role: (json['role'] ?? '').toString().toUpperCase(),
      email: json['email']?.toString(),
      name: json['name']?.toString(),
      phone: json['phone']?.toString(),
      status: json['status']?.toString(),
      tenantId: json['tenantId']?.toString(),
      image: json['image']?.toString(),
      phoneVerified: json['phoneVerified'] == true,
      createdAt: _tryParseDate(json['createdAt']),
    );
  }

  static Map<String, dynamic> toJson(AuthUser user) {
    return {
      'id': user.id,
      'role': user.role,
      'email': user.email,
      'name': user.name,
      'phone': user.phone,
      'status': user.status,
      'tenantId': user.tenantId,
      'image': user.image,
      'phoneVerified': user.phoneVerified,
      'createdAt': user.createdAt?.toIso8601String(),
    };
  }

  static DateTime? _tryParseDate(Object? value) {
    if (value == null) return null;
    return DateTime.tryParse(value.toString())?.toLocal();
  }
}

/// Authenticated account returned by `mcb-auth-service`.
class AuthUser {
  const AuthUser({
    required this.id,
    required this.role,
    this.email,
    this.name,
    this.phone,
    this.status,
    this.tenantId,
    this.image,
    this.phoneVerified = false,
    this.createdAt,
  });

  final String id;
  final String role;
  final String? email;
  final String? name;
  final String? phone;
  final String? status;
  final String? tenantId;
  final String? image;
  final bool phoneVerified;
  final DateTime? createdAt;

  bool hasRole(String wireRole) => role.toUpperCase() == wireRole.toUpperCase();

  String get displayName {
    final candidate = name?.trim();
    if (candidate != null && candidate.isNotEmpty) return candidate;
    final mail = email?.trim();
    if (mail != null && mail.isNotEmpty) return mail;
    final number = phone?.trim();
    if (number != null && number.isNotEmpty) return number;
    return 'Medi Car BD user';
  }

  AuthUser copyWith({
    String? id,
    String? role,
    String? email,
    String? name,
    String? phone,
    String? status,
    String? tenantId,
    String? image,
    bool? phoneVerified,
    DateTime? createdAt,
  }) {
    return AuthUser(
      id: id ?? this.id,
      role: role ?? this.role,
      email: email ?? this.email,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      status: status ?? this.status,
      tenantId: tenantId ?? this.tenantId,
      image: image ?? this.image,
      phoneVerified: phoneVerified ?? this.phoneVerified,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}

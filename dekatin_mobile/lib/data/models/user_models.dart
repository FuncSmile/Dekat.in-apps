class UserProfile {
  const UserProfile({
    required this.id,
    required this.name,
    required this.email,
    required this.roles,
    required this.createdAt,
    required this.updatedAt,
    this.phoneNumber,
    this.profileImage,
  });

  final String id;
  final String name;
  final String email;
  final String? phoneNumber;
  final String? profileImage;
  final List<String> roles;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isVendor => roles.contains('VENDOR');
  bool get isCustomer => roles.contains('CUSTOMER');

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      phoneNumber: json['phone_number']?.toString(),
      profileImage: json['profile_image']?.toString(),
      roles: (json['roles'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      createdAt:
          DateTime.tryParse(json['created_at']?.toString() ?? '') ??
          DateTime.now().toUtc(),
      updatedAt:
          DateTime.tryParse(json['updated_at']?.toString() ?? '') ??
          DateTime.now().toUtc(),
    );
  }
}

class AuthSession {
  const AuthSession({
    required this.user,
    required this.accessToken,
    required this.refreshToken,
    required this.tokenType,
    required this.expiresIn,
  });

  final UserProfile user;
  final String accessToken;
  final String refreshToken;
  final String tokenType;
  final int expiresIn;

  factory AuthSession.fromJson(Map<String, dynamic> json) {
    return AuthSession(
      user: UserProfile.fromJson(json['user'] as Map<String, dynamic>),
      accessToken: json['access_token']?.toString() ?? '',
      refreshToken: json['refresh_token']?.toString() ?? '',
      tokenType: json['token_type']?.toString() ?? 'Bearer',
      expiresIn: (json['expires_in'] as num?)?.toInt() ?? 900,
    );
  }
}

class RoleItem {
  const RoleItem({required this.id, required this.name});

  final String id;
  final String name;

  factory RoleItem.fromJson(Map<String, dynamic> json) {
    return RoleItem(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
    );
  }
}

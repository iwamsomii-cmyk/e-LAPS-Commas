enum UserRole { admin, viewer }

extension UserRoleX on UserRole {
  String get label => this == UserRole.admin ? 'Admin' : 'Mtazamaji';

  /// Admin anaweza kuhariri hisa, wanahisa, na kila kitu.
  bool get canEditShares => this == UserRole.admin;
  bool get canManageUsers => this == UserRole.admin;

  /// Manager Daily ni ya siri ya Admin tu.
  bool get canUseDaily => this == UserRole.admin;
}

class AppUser {
  final int id;
  final String username;
  final String fullName;
  final UserRole role;
  final bool active;
  final DateTime createdAt;

  const AppUser({
    required this.id,
    required this.username,
    required this.fullName,
    required this.role,
    required this.active,
    required this.createdAt,
  });

  factory AppUser.fromMap(Map<String, Object?> m) => AppUser(
        id: m['id'] as int,
        username: m['username'] as String,
        fullName: m['full_name'] as String,
        role: UserRole.values.firstWhere(
          (r) => r.name == m['role'],
          orElse: () => UserRole.viewer,
        ),
        active: (m['active'] as int) == 1,
        createdAt: DateTime.parse(m['created_at'] as String),
      );
}

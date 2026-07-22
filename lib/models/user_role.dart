enum UserRole { manager, advisor, admin }

extension UserRoleX on UserRole {
  static UserRole fromString(String value) {
    switch (value) {
      case 'manager':
        return UserRole.manager;
      case 'advisor':
        return UserRole.advisor;
      case 'admin':
        return UserRole.admin;
      default:
        throw ArgumentError('Unknown role string: $value');
    }
  }

  String get value {
    switch (this) {
      case UserRole.manager:
        return 'manager';
      case UserRole.advisor:
        return 'advisor';
      case UserRole.admin:
        return 'admin';
    }
  }

  String get label {
    switch (this) {
      case UserRole.manager:
        return 'Manager';
      case UserRole.advisor:
        return 'Advisor';
      case UserRole.admin:
        return 'Admin';
    }
  }

  bool get isManager => this == UserRole.manager;
  bool get isAdvisor => this == UserRole.advisor;
  bool get isAdmin => this == UserRole.admin;

  /// Mirrors applyPermissions(): admins never write; advisors write only their own data;
  /// managers write their own data, plus leaderNotes on a viewed advisor's week.
  bool get canWriteOwnData => this != UserRole.admin;
}

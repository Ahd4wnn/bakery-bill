enum AppRole { admin, owner, salesperson, productionStaff }

AppRole roleFromJson(String value) {
  switch (value) {
    case 'ADMIN':
      return AppRole.admin;
    case 'OWNER':
      return AppRole.owner;
    case 'SALESPERSON':
      return AppRole.salesperson;
    case 'PRODUCTION_STAFF':
      return AppRole.productionStaff;
    default:
      throw ArgumentError('Unknown role: $value');
  }
}

class AppUser {
  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.bakeryId,
    this.bakeryName,
  });

  final String id;
  final String name;
  final String email;
  final AppRole role;
  final String? bakeryId;
  final String? bakeryName;

  factory AppUser.fromJson(Map<String, dynamic> json) {
    return AppUser(
      id: json['id'] as String,
      name: json['name'] as String,
      email: json['email'] as String,
      role: roleFromJson(json['role'] as String),
      bakeryId: json['bakeryId'] as String?,
      bakeryName: json['bakeryName'] as String?,
    );
  }
}

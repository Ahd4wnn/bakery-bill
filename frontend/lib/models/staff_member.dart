import 'app_user.dart';

class StaffMember {
  const StaffMember({
    required this.id,
    required this.name,
    required this.email,
    this.phone,
    required this.role,
    required this.isActive,
  });

  final String id;
  final String name;
  final String email;
  final String? phone;
  final AppRole role;
  final bool isActive;

  factory StaffMember.fromJson(Map<String, dynamic> json) {
    return StaffMember(
      id: json['id'] as String,
      name: json['name'] as String,
      email: json['email'] as String,
      phone: json['phone'] as String?,
      role: roleFromJson(json['role'] as String),
      isActive: json['isActive'] as bool,
    );
  }
}

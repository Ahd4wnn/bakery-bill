/// A customer as seen from the platform Admin's cross-bakery view -- the
/// same core fields as [Customer], plus which bakery/owner it belongs to.
class AdminCustomer {
  const AdminCustomer({
    required this.id,
    required this.name,
    this.phone,
    this.email,
    this.address,
    required this.createdAt,
    required this.bakeryId,
    required this.bakeryName,
    required this.ownerName,
  });

  final String id;
  final String name;
  final String? phone;
  final String? email;
  final String? address;
  final DateTime createdAt;
  final String bakeryId;
  final String bakeryName;
  final String ownerName;

  factory AdminCustomer.fromJson(Map<String, dynamic> json) {
    return AdminCustomer(
      id: json['id'] as String,
      name: json['name'] as String,
      phone: json['phone'] as String?,
      email: json['email'] as String?,
      address: json['address'] as String?,
      createdAt: DateTime.parse(json['createdAt'] as String),
      bakeryId: json['bakeryId'] as String,
      bakeryName: json['bakeryName'] as String,
      ownerName: json['ownerName'] as String,
    );
  }
}

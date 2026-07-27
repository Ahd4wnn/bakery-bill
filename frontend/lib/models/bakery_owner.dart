class BakeryInfo {
  const BakeryInfo({
    required this.id,
    required this.name,
    this.address,
    this.phone,
    this.email,
  });

  final String id;
  final String name;
  final String? address;
  final String? phone;
  final String? email;

  factory BakeryInfo.fromJson(Map<String, dynamic> json) {
    return BakeryInfo(
      id: json['id'] as String,
      name: json['name'] as String,
      address: json['address'] as String?,
      phone: json['phone'] as String?,
      email: json['email'] as String?,
    );
  }
}

class BakeryOwner {
  const BakeryOwner({
    required this.id,
    required this.name,
    required this.email,
    this.phone,
    required this.isActive,
    this.bakery,
    this.salespersonCount = 0,
    this.productionStaffCount = 0,
    this.totalSales = 0,
    this.totalRevenue = 0,
    this.trialEndsAt,
    this.isSubscribed = false,
    this.enforceSubscription = false,
    this.subscriptionLocked = false,
  });

  final String id;
  final String name;
  final String email;
  final String? phone;
  final bool isActive;
  final BakeryInfo? bakery;
  final int salespersonCount;
  final int productionStaffCount;
  final int totalSales;
  final double totalRevenue;

  /// Trial/subscription status for this owner's bakery -- null `trialEndsAt`
  /// only happens if the owner somehow has no bakery yet.
  final DateTime? trialEndsAt;
  final bool isSubscribed;
  final bool enforceSubscription;
  final bool subscriptionLocked;

  int get totalStaff => salespersonCount + productionStaffCount;

  int? get daysLeftInTrial => trialEndsAt?.difference(DateTime.now()).inDays;

  factory BakeryOwner.fromJson(Map<String, dynamic> json) {
    return BakeryOwner(
      id: json['id'] as String,
      name: json['name'] as String,
      email: json['email'] as String,
      phone: json['phone'] as String?,
      isActive: json['isActive'] as bool,
      bakery: json['bakery'] != null ? BakeryInfo.fromJson(json['bakery'] as Map<String, dynamic>) : null,
      salespersonCount: json['salespersonCount'] as int? ?? 0,
      productionStaffCount: json['productionStaffCount'] as int? ?? 0,
      totalSales: json['totalSales'] as int? ?? 0,
      totalRevenue: double.parse((json['totalRevenue'] ?? 0).toString()),
      trialEndsAt: json['trialEndsAt'] != null ? DateTime.parse(json['trialEndsAt'] as String) : null,
      isSubscribed: json['isSubscribed'] as bool? ?? false,
      enforceSubscription: json['enforceSubscription'] as bool? ?? false,
      subscriptionLocked: json['subscriptionLocked'] as bool? ?? false,
    );
  }
}

/// The current bakery's own details -- fetched by any staff member (e.g.
/// Salesperson checkout needs the UPI ID), editable by the Owner only.
class BakeryDetails {
  const BakeryDetails({
    required this.id,
    required this.name,
    this.address,
    this.phone,
    this.email,
    this.upiId,
    this.gstEnabled = true,
    this.gstRate = 5,
    required this.trialEndsAt,
    this.isSubscribed = false,
    this.enforceSubscription = false,
    this.subscriptionLocked = false,
  });

  final String id;
  final String name;
  final String? address;
  final String? phone;
  final String? email;
  final String? upiId;

  /// Some bakeries are entirely GST-exempt -- this is a single bakery-wide
  /// switch (set by the Owner in Settings), not a per-product one, so
  /// checkout either applies GST to the whole bill or doesn't at all.
  final bool gstEnabled;
  final double gstRate;

  /// Trial/subscription: `subscriptionLocked` is computed server-side from
  /// the other three fields and is what every workspace should actually
  /// branch on -- it already accounts for `enforceSubscription` (Admin's
  /// per-bakery exemption) so the UI never has to re-derive the lock logic.
  final DateTime trialEndsAt;
  final bool isSubscribed;
  final bool enforceSubscription;
  final bool subscriptionLocked;

  int get daysLeftInTrial => trialEndsAt.difference(DateTime.now()).inDays;

  factory BakeryDetails.fromJson(Map<String, dynamic> json) {
    return BakeryDetails(
      id: json['id'] as String,
      name: json['name'] as String,
      address: json['address'] as String?,
      phone: json['phone'] as String?,
      email: json['email'] as String?,
      upiId: json['upiId'] as String?,
      gstEnabled: json['gstEnabled'] as bool? ?? true,
      gstRate: double.parse((json['gstRate'] ?? 5).toString()),
      trialEndsAt: DateTime.parse(json['trialEndsAt'] as String),
      isSubscribed: json['isSubscribed'] as bool? ?? false,
      enforceSubscription: json['enforceSubscription'] as bool? ?? false,
      subscriptionLocked: json['subscriptionLocked'] as bool? ?? false,
    );
  }
}

class SalesTrendPoint {
  const SalesTrendPoint({required this.date, required this.count, required this.revenue});

  final DateTime date;
  final int count;
  final double revenue;

  factory SalesTrendPoint.fromJson(Map<String, dynamic> json) {
    return SalesTrendPoint(
      date: DateTime.parse(json['date'] as String),
      count: json['count'] as int,
      revenue: double.parse(json['revenue'].toString()),
    );
  }
}

class AdminOverview {
  const AdminOverview({
    required this.totalBakeries,
    required this.activeBakeries,
    required this.totalOwners,
    required this.activeOwners,
    required this.totalSalespeople,
    required this.totalProductionStaff,
    required this.totalCustomers,
    required this.totalSales,
    required this.totalRevenue,
    required this.salesTrend,
  });

  final int totalBakeries;
  final int activeBakeries;
  final int totalOwners;
  final int activeOwners;
  final int totalSalespeople;
  final int totalProductionStaff;
  final int totalCustomers;
  final int totalSales;
  final double totalRevenue;
  final List<SalesTrendPoint> salesTrend;

  int get inactiveBakeries => totalBakeries - activeBakeries;
  int get totalStaff => totalSalespeople + totalProductionStaff;

  factory AdminOverview.fromJson(Map<String, dynamic> json) {
    return AdminOverview(
      totalBakeries: json['totalBakeries'] as int,
      activeBakeries: json['activeBakeries'] as int,
      totalOwners: json['totalOwners'] as int,
      activeOwners: json['activeOwners'] as int,
      totalSalespeople: json['totalSalespeople'] as int,
      totalProductionStaff: json['totalProductionStaff'] as int,
      totalCustomers: json['totalCustomers'] as int,
      totalSales: json['totalSales'] as int,
      totalRevenue: double.parse(json['totalRevenue'].toString()),
      salesTrend: ((json['salesTrend'] as List?) ?? [])
          .map((e) => SalesTrendPoint.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

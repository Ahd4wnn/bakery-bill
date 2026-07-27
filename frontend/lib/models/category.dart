class Category {
  const Category({
    required this.id,
    required this.name,
    this.color,
    this.icon,
    this.productCount = 0,
  });

  final String id;
  final String name;
  final String? color;
  final String? icon;
  final int productCount;

  factory Category.fromJson(Map<String, dynamic> json) {
    return Category(
      id: json['id'] as String,
      name: json['name'] as String,
      color: json['color'] as String?,
      icon: json['icon'] as String?,
      productCount: (json['productCount'] as num?)?.toInt() ?? 0,
    );
  }
}

class ProductCategoryRef {
  const ProductCategoryRef({required this.id, required this.name});
  final String id;
  final String name;

  factory ProductCategoryRef.fromJson(Map<String, dynamic> json) {
    return ProductCategoryRef(id: json['id'] as String, name: json['name'] as String);
  }
}

class Product {
  const Product({
    required this.id,
    required this.name,
    this.description,
    required this.unitPrice,
    required this.unit,
    this.imageUrl,
    this.barcode,
    required this.reorderThreshold,
    required this.currentStock,
    required this.isLowStock,
    required this.isActive,
    this.category,
    this.isPending = false,
    this.isFailed = false,
    this.syncError,
  });

  final String id;
  final String name;
  final String? description;
  final double unitPrice;
  final String unit;
  final String? imageUrl;
  final String? barcode;
  final int reorderThreshold;
  final int currentStock;
  final bool isLowStock;
  final bool isActive;
  final ProductCategoryRef? category;

  /// Offline-sync bookkeeping — true only for locally-queued products not yet confirmed by the server.
  final bool isPending;
  final bool isFailed;
  final String? syncError;

  factory Product.fromJson(Map<String, dynamic> json) {
    return Product(
      id: json['id'] as String,
      name: json['name'] as String,
      description: json['description'] as String?,
      unitPrice: double.parse(json['unitPrice'].toString()),
      unit: json['unit'] as String,
      imageUrl: json['imageUrl'] as String?,
      barcode: json['barcode'] as String?,
      reorderThreshold: (json['reorderThreshold'] as num).toInt(),
      currentStock: (json['currentStock'] as num).toInt(),
      isLowStock: json['isLowStock'] as bool,
      isActive: json['isActive'] as bool,
      category: json['category'] != null
          ? ProductCategoryRef.fromJson(json['category'] as Map<String, dynamic>)
          : null,
    );
  }
}

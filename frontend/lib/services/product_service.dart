import 'dart:async';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/network/api_client.dart';
import '../core/offline/offline_database.dart';
import '../models/product.dart';
import '../models/stock_batch.dart';
import 'auth_controller.dart';

final productServiceProvider = Provider<ProductService>((ref) => ProductService(ref.read(dioProvider)));

class ProductsQuery {
  const ProductsQuery({this.search, this.categoryId, this.lowStockOnly = false, this.includeInactive = false});
  final String? search;
  final String? categoryId;
  final bool lowStockOnly;
  final bool includeInactive;

  @override
  bool operator ==(Object other) =>
      other is ProductsQuery &&
      other.search == search &&
      other.categoryId == categoryId &&
      other.lowStockOnly == lowStockOnly &&
      other.includeInactive == includeInactive;

  @override
  int get hashCode => Object.hash(search, categoryId, lowStockOnly, includeInactive);
}

final productsProvider = FutureProvider.autoDispose.family<List<Product>, ProductsQuery>((ref, query) {
  return ref.read(productServiceProvider).listProducts(query);
});

final batchesProvider = FutureProvider.autoDispose.family<List<StockBatch>, String>((ref, productId) {
  return ref.read(productServiceProvider).listBatches(productId);
});

class ProductService {
  ProductService(this._dio);
  final Dio _dio;

  /// Falls back to the local read-through cache when the request never
  /// reaches the server (offline) -- but only for the plain "all products"
  /// query, since search/filter results aren't meaningfully cacheable.
  Future<List<Product>> listProducts(ProductsQuery query) async {
    try {
      final response = await _dio.get('/products', queryParameters: {
        if (query.search != null && query.search!.isNotEmpty) 'search': query.search,
        if (query.categoryId != null) 'categoryId': query.categoryId,
        if (query.lowStockOnly) 'lowStockOnly': 'true',
        if (query.includeInactive) 'includeInactive': 'true',
      });
      final products = (response.data as List).map((e) => Product.fromJson(e as Map<String, dynamic>)).toList();
      if (query.search == null && query.categoryId == null && !query.lowStockOnly && !query.includeInactive) {
        unawaited(_cacheProducts(products));
      }
      return products;
    } on DioException catch (e) {
      final isConnectivityError = e.response == null;
      if (isConnectivityError && query.search == null && query.categoryId == null && !query.lowStockOnly) {
        return _readCachedProducts();
      }
      rethrow;
    }
  }

  Future<void> _cacheProducts(List<Product> products) {
    return OfflineDatabase.instance.replaceCachedProducts(
      products
          .map((p) => {
                'id': p.id,
                'name': p.name,
                'unitPrice': p.unitPrice,
                'unit': p.unit,
                'currentStock': p.currentStock,
                'isActive': p.isActive ? 1 : 0,
                'categoryName': p.category?.name,
                'imageUrl': p.imageUrl,
              })
          .toList(),
    );
  }

  Future<List<Product>> _readCachedProducts() async {
    final rows = await OfflineDatabase.instance.readCachedProducts();
    return rows
        .map((row) => Product(
              id: row['id'] as String,
              name: row['name'] as String,
              unitPrice: (row['unitPrice'] as num).toDouble(),
              unit: row['unit'] as String,
              reorderThreshold: 0,
              currentStock: (row['currentStock'] as num).toInt(),
              isLowStock: false,
              isActive: (row['isActive'] as int) == 1,
              category: null,
            ))
        .toList();
  }

  Future<Product> createProduct({
    required String name,
    String? categoryId,
    String? description,
    required double unitPrice,
    String unit = 'pcs',
    String? barcode,
    int reorderThreshold = 5,
    Uint8List? imageBytes,
    String? imageFilename,
  }) {
    return apiGuard(() async {
      final response = await _dio.post(
        '/products',
        data: FormData.fromMap({
          'name': name,
          if (categoryId != null) 'categoryId': categoryId,
          if (description != null) 'description': description,
          'unitPrice': unitPrice.toString(),
          'unit': unit,
          if (barcode != null) 'barcode': barcode,
          'reorderThreshold': reorderThreshold.toString(),
          if (imageBytes != null)
            'image': MultipartFile.fromBytes(imageBytes, filename: imageFilename ?? 'product.jpg'),
        }),
      );
      return Product.fromJson(response.data as Map<String, dynamic>);
    });
  }

  Future<void> updateProduct(
    String id, {
    String? name,
    String? categoryId,
    String? description,
    double? unitPrice,
    String? unit,
    String? barcode,
    int? reorderThreshold,
    Uint8List? imageBytes,
    String? imageFilename,
  }) {
    return apiGuard(
      () => _dio.patch(
        '/products/$id',
        data: FormData.fromMap({
          if (name != null) 'name': name,
          if (categoryId != null) 'categoryId': categoryId,
          if (description != null) 'description': description,
          if (unitPrice != null) 'unitPrice': unitPrice.toString(),
          if (unit != null) 'unit': unit,
          if (barcode != null) 'barcode': barcode,
          if (reorderThreshold != null) 'reorderThreshold': reorderThreshold.toString(),
          if (imageBytes != null)
            'image': MultipartFile.fromBytes(imageBytes, filename: imageFilename ?? 'product.jpg'),
        }),
      ),
    );
  }

  Future<void> setActive(String id, bool isActive) {
    return apiGuard(() => _dio.patch('/products/$id/active', data: {'isActive': isActive}));
  }

  Future<void> adjustStock(String id, {required int delta, required String reason}) {
    return apiGuard(() => _dio.patch('/products/$id/adjust-stock', data: {'delta': delta, 'reason': reason}));
  }

  Future<void> deleteProduct(String id) {
    return apiGuard(() => _dio.delete('/products/$id'));
  }

  Future<List<StockBatch>> listBatches(String productId) async {
    final response = await _dio.get('/batches', queryParameters: {'productId': productId});
    return (response.data as List).map((e) => StockBatch.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<void> createBatch({
    required String productId,
    required String batchNo,
    required DateTime mfgDate,
    required DateTime expDate,
    required int quantity,
  }) {
    return apiGuard(
      () => _dio.post('/batches', data: {
        'productId': productId,
        'batchNo': batchNo,
        'mfgDate': mfgDate.toIso8601String(),
        'expDate': expDate.toIso8601String(),
        'quantity': quantity,
      }),
    );
  }

  Future<void> deleteBatch(String id) {
    return apiGuard(() => _dio.delete('/batches/$id'));
  }

  /// [rows] are already-parsed CSV/Excel rows (file parsing happens
  /// entirely client-side in BulkUploadScreen) -- this just sends validated
  /// JSON, same as every other write. Returns a per-row created/failed
  /// summary from the server.
  Future<BulkUploadResult> bulkCreateProducts(List<Map<String, dynamic>> rows) {
    return apiGuard(() async {
      final response = await _dio.post('/products/bulk', data: {'rows': rows});
      return BulkUploadResult.fromJson(response.data as Map<String, dynamic>);
    });
  }
}

class BulkUploadResult {
  const BulkUploadResult({required this.created, required this.failed, required this.rowResults});
  final int created;
  final int failed;
  final List<BulkUploadRowResult> rowResults;

  factory BulkUploadResult.fromJson(Map<String, dynamic> json) {
    return BulkUploadResult(
      created: json['created'] as int,
      failed: json['failed'] as int,
      rowResults: (json['results'] as List)
          .map((e) => BulkUploadRowResult.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class BulkUploadRowResult {
  const BulkUploadRowResult({required this.row, required this.name, required this.status, this.error});
  final int row;
  final String name;
  final String status;
  final String? error;

  factory BulkUploadRowResult.fromJson(Map<String, dynamic> json) {
    return BulkUploadRowResult(
      row: json['row'] as int,
      name: json['name'] as String,
      status: json['status'] as String,
      error: json['error'] as String?,
    );
  }
}

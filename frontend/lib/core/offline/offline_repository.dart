import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../../models/product.dart';
import '../../models/sale.dart';
import 'offline_database.dart';

const _uuid = Uuid();

class PendingBatchInput {
  const PendingBatchInput({required this.batchNo, required this.quantity, required this.mfgDate, required this.expDate});
  final String batchNo;
  final int quantity;
  final DateTime mfgDate;
  final DateTime expDate;
}

class PendingCartLine {
  const PendingCartLine({
    required this.productId,
    required this.productName,
    required this.unit,
    required this.unitPrice,
    required this.quantity,
  });

  final String productId;
  final String productName;
  final String unit;
  final double unitPrice;
  final int quantity;
}

/// Reads/writes the offline outbox. Kept separate from [SyncService] so the
/// checkout flow (writer) and Sales History (reader) don't need to know
/// about sync mechanics.
///
/// Web has no persistent SQLite here (see [OfflineDatabase]), so on web this
/// queues nothing durable -- `queueSale` still returns a synthetic receipt
/// so checkout doesn't break, but it won't survive a refresh or ever sync.
/// Real offline billing is an Android feature.
class OfflineRepository {
  final _instance = OfflineDatabase.instance;

  /// Queues a sale (and, if the customer is new, a customer) for sync.
  /// Returns a synthetic [Sale] so the receipt screen works unmodified.
  Future<Sale> queueSale({
    String? existingCustomerId,
    String? newCustomerName,
    String? newCustomerPhone,
    required List<PendingCartLine> items,
    required double discount,
    required double tax,
    required PaymentMethod paymentMethod,
    required double amountPaid,
  }) async {
    final saleLocalId = _uuid.v4();
    final clientRequestId = _uuid.v4();
    final createdAt = DateTime.now();

    if (!kIsWeb) {
      final db = await _instance.rawDatabase();
      String? pendingCustomerLocalId;
      if (existingCustomerId == null && newCustomerName != null) {
        pendingCustomerLocalId = _uuid.v4();
        await db.insert('pending_customers', {
          'localId': pendingCustomerLocalId,
          'name': newCustomerName,
          'phone': newCustomerPhone,
          'status': 'pending',
        });
      }

      await db.insert('pending_sales', {
        'localId': saleLocalId,
        'clientRequestId': clientRequestId,
        'customerId': existingCustomerId,
        'pendingCustomerLocalId': pendingCustomerLocalId,
        'discount': discount,
        'tax': tax,
        'paymentMethod': paymentMethod.toJsonValue(),
        'amountPaid': amountPaid,
        'createdAt': createdAt.toIso8601String(),
        'status': 'pending',
      });

      for (final item in items) {
        await db.insert('pending_sale_items', {
          'pendingSaleLocalId': saleLocalId,
          'productId': item.productId,
          'productName': item.productName,
          'unit': item.unit,
          'unitPrice': item.unitPrice,
          'quantity': item.quantity,
        });
      }
    }

    final subtotal = items.fold<double>(0, (sum, i) => sum + i.unitPrice * i.quantity);
    return Sale(
      id: 'local-$saleLocalId',
      invoiceNo: 'PENDING-${saleLocalId.substring(0, 8)}',
      subtotal: subtotal,
      discount: discount,
      tax: tax,
      totalAmount: subtotal - discount + tax,
      paymentMethod: paymentMethod,
      amountPaid: amountPaid,
      createdAt: createdAt,
      items: items
          .map((i) => SaleItem(
                productId: i.productId,
                productName: i.productName,
                unit: i.unit,
                quantity: i.quantity,
                unitPrice: i.unitPrice,
                subtotal: i.unitPrice * i.quantity,
              ))
          .toList(),
      customerName: newCustomerName,
      salespersonName: 'You',
      isPending: true,
    );
  }

  Future<List<Sale>> readPendingSales() async {
    if (kIsWeb) return [];
    final db = await _instance.rawDatabase();
    final saleRows = await db.query('pending_sales', where: "status IN ('pending','failed')", orderBy: 'createdAt DESC');
    final sales = <Sale>[];
    for (final row in saleRows) {
      final itemRows = await db.query('pending_sale_items', where: 'pendingSaleLocalId = ?', whereArgs: [row['localId']]);
      sales.add(Sale(
        id: 'local-${row['localId']}',
        invoiceNo: 'PENDING-${(row['localId'] as String).substring(0, 8)}',
        subtotal: itemRows.fold<double>(0, (sum, i) => sum + (i['unitPrice'] as num) * (i['quantity'] as num)),
        discount: (row['discount'] as num).toDouble(),
        tax: (row['tax'] as num).toDouble(),
        totalAmount: 0 +
            itemRows.fold<double>(0, (sum, i) => sum + (i['unitPrice'] as num) * (i['quantity'] as num)) -
            (row['discount'] as num).toDouble() +
            (row['tax'] as num).toDouble(),
        paymentMethod: PaymentMethodJson.fromJson(row['paymentMethod'] as String),
        amountPaid: (row['amountPaid'] as num).toDouble(),
        createdAt: DateTime.parse(row['createdAt'] as String),
        items: itemRows
            .map((i) => SaleItem(
                  productId: i['productId'] as String,
                  productName: i['productName'] as String,
                  unit: i['unit'] as String,
                  quantity: (i['quantity'] as num).toInt(),
                  unitPrice: (i['unitPrice'] as num).toDouble(),
                  subtotal: (i['unitPrice'] as num).toDouble() * (i['quantity'] as num).toInt(),
                ))
            .toList(),
        salespersonName: 'You',
        isPending: row['status'] == 'pending',
        isFailed: row['status'] == 'failed',
        syncError: row['syncError'] as String?,
      ));
    }
    return sales;
  }

  Future<int> countPending() async {
    if (kIsWeb) return 0;
    final db = await _instance.rawDatabase();
    final sales = await db.rawQuery("SELECT COUNT(*) as c FROM pending_sales WHERE status = 'pending'");
    final products = await db.rawQuery("SELECT COUNT(*) as c FROM pending_products WHERE status = 'pending'");
    return (Sqflite.firstIntValue(sales) ?? 0) + (Sqflite.firstIntValue(products) ?? 0);
  }

  Future<void> discard(String localId) async {
    if (kIsWeb) return;
    final db = await _instance.rawDatabase();
    await db.delete('pending_sale_items', where: 'pendingSaleLocalId = ?', whereArgs: [localId]);
    await db.delete('pending_sales', where: 'localId = ?', whereArgs: [localId]);
  }

  /// Queues a new product (and, if given, its first stock batch) for sync.
  /// Returns a synthetic [Product] so the "Add Product" flow works
  /// unmodified, clearly labeled as pending in its UI.
  Future<Product> queueProduct({
    required String name,
    String? categoryId,
    String? description,
    required double unitPrice,
    required String unit,
    int reorderThreshold = 5,
    Uint8List? imageBytes,
    String? imageFilename,
    PendingBatchInput? batch,
  }) async {
    final localId = _uuid.v4();
    final createdAt = DateTime.now();

    if (!kIsWeb) {
      final db = await _instance.rawDatabase();
      await db.insert('pending_products', {
        'localId': localId,
        'name': name,
        'categoryId': categoryId,
        'description': description,
        'unitPrice': unitPrice,
        'unit': unit,
        'reorderThreshold': reorderThreshold,
        'imageBytes': imageBytes,
        'imageFilename': imageFilename,
        'batchNo': batch?.batchNo,
        'batchQuantity': batch?.quantity,
        'batchMfgDate': batch?.mfgDate.toIso8601String(),
        'batchExpDate': batch?.expDate.toIso8601String(),
        'createdAt': createdAt.toIso8601String(),
        'status': 'pending',
      });
    }

    return Product(
      id: 'local-$localId',
      name: name,
      description: description,
      unitPrice: unitPrice,
      unit: unit,
      reorderThreshold: reorderThreshold,
      currentStock: batch?.quantity ?? 0,
      isLowStock: false,
      isActive: true,
      isPending: true,
    );
  }

  Future<List<Product>> readPendingProducts() async {
    if (kIsWeb) return [];
    final db = await _instance.rawDatabase();
    final rows = await db.query('pending_products', where: "status IN ('pending','failed')", orderBy: 'createdAt DESC');
    return rows
        .map((row) => Product(
              id: 'local-${row['localId']}',
              name: row['name'] as String,
              description: row['description'] as String?,
              unitPrice: (row['unitPrice'] as num).toDouble(),
              unit: row['unit'] as String,
              reorderThreshold: (row['reorderThreshold'] as num).toInt(),
              currentStock: (row['batchQuantity'] as num?)?.toInt() ?? 0,
              isLowStock: false,
              isActive: true,
              isPending: row['status'] == 'pending',
              isFailed: row['status'] == 'failed',
              syncError: row['syncError'] as String?,
            ))
        .toList();
  }

  Future<void> discardProduct(String localId) async {
    if (kIsWeb) return;
    final db = await _instance.rawDatabase();
    await db.delete('pending_products', where: 'localId = ?', whereArgs: [localId]);
  }
}

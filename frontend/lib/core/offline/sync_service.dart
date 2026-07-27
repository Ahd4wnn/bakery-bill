import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/sale.dart';
import '../../services/auth_controller.dart';
import '../../services/customer_service.dart';
import '../../services/product_service.dart';
import '../../services/sale_service.dart';
import 'offline_database.dart';

final syncServiceProvider = Provider<SyncService>((ref) => SyncService(ref));

/// Replays queued offline sales/customers through the *existing* service
/// calls -- no sale logic is duplicated client-side, so the server remains
/// the single source of truth for stock, pricing, and invoice numbers.
class SyncService {
  SyncService(this._ref);
  final Ref _ref;
  final _db = OfflineDatabase.instance;
  bool _syncing = false;

  Future<void> syncPending() async {
    if (kIsWeb || _syncing) return;
    _syncing = true;
    try {
      await _syncPendingCustomers();
      await _syncPendingSales();
      await _syncPendingProducts();
    } finally {
      _syncing = false;
    }
  }

  Future<void> _syncPendingCustomers() async {
    final db = await _db.rawDatabase();
    final rows = await db.query('pending_customers', where: "status = 'pending'");
    for (final row in rows) {
      try {
        final customer = await _ref.read(customerServiceProvider).createCustomer(
              name: row['name'] as String,
              phone: row['phone'] as String?,
              email: row['email'] as String?,
              address: row['address'] as String?,
            );
        await db.update(
          'pending_customers',
          {'status': 'synced', 'serverCustomerId': customer.id},
          where: 'localId = ?',
          whereArgs: [row['localId']],
        );
      } on ApiException catch (e) {
        // Connectivity errors: leave as pending, retry next trigger.
        // Real rejections (e.g. validation) would need manual attention too,
        // but a customer create has no stock/invoice side effects to protect.
        if (!e.isConnectivityError) {
          await db.update('pending_customers', {'status': 'failed'}, where: 'localId = ?', whereArgs: [row['localId']]);
        }
      }
    }
  }

  Future<void> _syncPendingSales() async {
    final db = await _db.rawDatabase();
    final rows = await db.query('pending_sales', where: "status = 'pending'", orderBy: 'createdAt ASC');

    for (final row in rows) {
      String? customerId = row['customerId'] as String?;
      final pendingCustomerLocalId = row['pendingCustomerLocalId'] as String?;
      if (customerId == null && pendingCustomerLocalId != null) {
        final customerRows = await db.query('pending_customers', where: 'localId = ?', whereArgs: [pendingCustomerLocalId]);
        if (customerRows.isEmpty || customerRows.first['status'] != 'synced') {
          continue; // wait for the customer to sync first
        }
        customerId = customerRows.first['serverCustomerId'] as String?;
      }

      final itemRows = await db.query('pending_sale_items', where: 'pendingSaleLocalId = ?', whereArgs: [row['localId']]);
      final items = itemRows
          .map((i) => CartLine(productId: i['productId'] as String, quantity: (i['quantity'] as num).toInt()))
          .toList();

      try {
        final sale = await _ref.read(saleServiceProvider).createSale(
              customerId: customerId,
              items: items,
              discount: (row['discount'] as num).toDouble(),
              tax: (row['tax'] as num).toDouble(),
              paymentMethod: PaymentMethodJson.fromJson(row['paymentMethod'] as String),
              amountPaid: (row['amountPaid'] as num).toDouble(),
              clientRequestId: row['clientRequestId'] as String,
            );
        await db.update(
          'pending_sales',
          {'status': 'synced', 'serverSaleId': sale.id, 'serverInvoiceNo': sale.invoiceNo},
          where: 'localId = ?',
          whereArgs: [row['localId']],
        );
        _ref.invalidate(salesProvider);
      } on ApiException catch (e) {
        if (!e.isConnectivityError) {
          // A real rejection (e.g. a stock conflict from two offline devices
          // selling the last unit) -- surfaced for manual review, never
          // silently dropped or retried forever.
          await db.update(
            'pending_sales',
            {'status': 'failed', 'syncError': e.message},
            where: 'localId = ?',
            whereArgs: [row['localId']],
          );
        }
        // Connectivity errors: leave as pending, retry next trigger.
      }
    }
  }

  Future<void> _syncPendingProducts() async {
    final db = await _db.rawDatabase();
    final rows = await db.query('pending_products', where: "status = 'pending'", orderBy: 'createdAt ASC');

    for (final row in rows) {
      try {
        final created = await _ref.read(productServiceProvider).createProduct(
              name: row['name'] as String,
              categoryId: row['categoryId'] as String?,
              description: row['description'] as String?,
              unitPrice: (row['unitPrice'] as num).toDouble(),
              unit: row['unit'] as String,
              reorderThreshold: (row['reorderThreshold'] as num).toInt(),
              imageBytes: row['imageBytes'] as Uint8List?,
              imageFilename: row['imageFilename'] as String?,
            );

        final batchQuantity = row['batchQuantity'] as num?;
        if (batchQuantity != null && batchQuantity > 0) {
          await _ref.read(productServiceProvider).createBatch(
                productId: created.id,
                batchNo: row['batchNo'] as String? ?? 'B1',
                mfgDate: DateTime.parse(row['batchMfgDate'] as String),
                expDate: DateTime.parse(row['batchExpDate'] as String),
                quantity: batchQuantity.toInt(),
              );
        }

        await db.update(
          'pending_products',
          {'status': 'synced', 'serverProductId': created.id},
          where: 'localId = ?',
          whereArgs: [row['localId']],
        );
        _ref.invalidate(productsProvider);
      } on ApiException catch (e) {
        if (!e.isConnectivityError) {
          // A real rejection (e.g. a duplicate barcode) -- surfaced for
          // manual review rather than retried forever or silently dropped.
          await db.update(
            'pending_products',
            {'status': 'failed', 'syncError': e.message},
            where: 'localId = ?',
            whereArgs: [row['localId']],
          );
        }
        // Connectivity errors: leave as pending, retry next trigger.
      }
    }
  }
}

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

/// Local SQLite store used for two things while offline: a read-through
/// cache of products/customers (so the New Sale screen still shows
/// something), and an outbox of sales/customers queued while there's no
/// connectivity, replayed by [SyncService] once it returns.
///
/// Web has no real filesystem for plain `sqflite` (it needs a separate
/// WASM-backed driver to work there). Since a hosted web build is normally
/// used somewhere with a network connection anyway, every method here is a
/// graceful no-op on web instead of crashing -- full offline support is for
/// the Android app, the actual at-the-counter use case.
class OfflineDatabase {
  OfflineDatabase._();
  static final OfflineDatabase instance = OfflineDatabase._();

  Database? _db;

  Future<Database> get _database async {
    _db ??= await _open();
    return _db!;
  }

  /// Direct access for [OfflineRepository]'s outbox tables. Callers must
  /// guard with `kIsWeb` themselves -- this throws on web.
  Future<Database> rawDatabase() => _database;

  static const _pendingProductsTable = '''
    CREATE TABLE pending_products (
      localId TEXT PRIMARY KEY,
      name TEXT NOT NULL,
      categoryId TEXT,
      description TEXT,
      unitPrice REAL NOT NULL,
      unit TEXT NOT NULL,
      reorderThreshold INTEGER NOT NULL DEFAULT 5,
      imageBytes BLOB,
      imageFilename TEXT,
      batchNo TEXT,
      batchQuantity INTEGER,
      batchMfgDate TEXT,
      batchExpDate TEXT,
      createdAt TEXT NOT NULL,
      status TEXT NOT NULL DEFAULT 'pending',
      syncError TEXT,
      serverProductId TEXT
    )
  ''';

  Future<Database> _open() async {
    final path = join(await getDatabasesPath(), 'bakery_billing_offline.db');
    return openDatabase(
      path,
      version: 2,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE cached_products (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            unitPrice REAL NOT NULL,
            unit TEXT NOT NULL,
            currentStock INTEGER NOT NULL,
            isActive INTEGER NOT NULL,
            categoryName TEXT,
            imageUrl TEXT
          )
        ''');
        await db.execute('''
          CREATE TABLE cached_customers (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            phone TEXT,
            email TEXT,
            address TEXT
          )
        ''');
        await db.execute('''
          CREATE TABLE pending_customers (
            localId TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            phone TEXT,
            email TEXT,
            address TEXT,
            status TEXT NOT NULL DEFAULT 'pending',
            serverCustomerId TEXT
          )
        ''');
        await db.execute('''
          CREATE TABLE pending_sales (
            localId TEXT PRIMARY KEY,
            clientRequestId TEXT NOT NULL,
            customerId TEXT,
            pendingCustomerLocalId TEXT,
            discount REAL NOT NULL DEFAULT 0,
            tax REAL NOT NULL DEFAULT 0,
            paymentMethod TEXT NOT NULL,
            amountPaid REAL NOT NULL,
            createdAt TEXT NOT NULL,
            status TEXT NOT NULL DEFAULT 'pending',
            syncError TEXT,
            serverSaleId TEXT,
            serverInvoiceNo TEXT
          )
        ''');
        await db.execute('''
          CREATE TABLE pending_sale_items (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            pendingSaleLocalId TEXT NOT NULL,
            productId TEXT NOT NULL,
            productName TEXT NOT NULL,
            unit TEXT NOT NULL,
            unitPrice REAL NOT NULL,
            quantity INTEGER NOT NULL
          )
        ''');
        await db.execute(_pendingProductsTable);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute(_pendingProductsTable);
        }
      },
    );
  }

  Future<void> replaceCachedProducts(List<Map<String, Object?>> rows) async {
    if (kIsWeb) return;
    final db = await _database;
    await db.transaction((txn) async {
      await txn.delete('cached_products');
      for (final row in rows) {
        await txn.insert('cached_products', row, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
  }

  Future<List<Map<String, Object?>>> readCachedProducts() async {
    if (kIsWeb) return [];
    final db = await _database;
    return db.query('cached_products', orderBy: 'name ASC');
  }

  Future<void> replaceCachedCustomers(List<Map<String, Object?>> rows) async {
    if (kIsWeb) return;
    final db = await _database;
    await db.transaction((txn) async {
      await txn.delete('cached_customers');
      for (final row in rows) {
        await txn.insert('cached_customers', row, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
  }

  Future<List<Map<String, Object?>>> readCachedCustomers() async {
    if (kIsWeb) return [];
    final db = await _database;
    return db.query('cached_customers', orderBy: 'name ASC');
  }
}

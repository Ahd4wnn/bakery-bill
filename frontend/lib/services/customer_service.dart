import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/network/api_client.dart';
import '../core/offline/offline_database.dart';
import '../models/customer.dart';
import 'auth_controller.dart';

final customerServiceProvider = Provider<CustomerService>((ref) => CustomerService(ref.read(dioProvider)));

final customersProvider = FutureProvider.autoDispose.family<List<Customer>, String?>((ref, search) {
  return ref.read(customerServiceProvider).listCustomers(search: search);
});

class CustomerService {
  CustomerService(this._dio);
  final Dio _dio;

  /// Falls back to the local read-through cache when offline -- used by
  /// checkout's phone-match lookup so billing keeps working without a
  /// connection.
  Future<List<Customer>> listCustomers({String? search}) async {
    try {
      final response = await _dio.get('/customers', queryParameters: {
        if (search != null && search.isNotEmpty) 'search': search,
      });
      final customers = (response.data as List).map((e) => Customer.fromJson(e as Map<String, dynamic>)).toList();
      if (search == null) unawaited(_cacheCustomers(customers));
      return customers;
    } on DioException catch (e) {
      if (e.response == null) return _readCachedCustomers(search: search);
      rethrow;
    }
  }

  Future<void> _cacheCustomers(List<Customer> customers) {
    return OfflineDatabase.instance.replaceCachedCustomers(
      customers
          .map((c) => {'id': c.id, 'name': c.name, 'phone': c.phone, 'email': c.email, 'address': c.address})
          .toList(),
    );
  }

  Future<List<Customer>> _readCachedCustomers({String? search}) async {
    final rows = await OfflineDatabase.instance.readCachedCustomers();
    final customers = rows.map(
      (row) => Customer(
        id: row['id'] as String,
        name: row['name'] as String,
        phone: row['phone'] as String?,
        email: row['email'] as String?,
        address: row['address'] as String?,
        createdAt: DateTime.now(),
      ),
    );
    if (search == null || search.isEmpty) return customers.toList();
    final query = search.toLowerCase();
    return customers.where((c) => c.name.toLowerCase().contains(query) || (c.phone ?? '').contains(query)).toList();
  }

  Future<Customer> createCustomer({required String name, String? phone, String? email, String? address}) {
    return apiGuard(() async {
      final response = await _dio.post('/customers', data: {
        'name': name,
        if (phone != null && phone.isNotEmpty) 'phone': phone,
        if (email != null && email.isNotEmpty) 'email': email,
        if (address != null && address.isNotEmpty) 'address': address,
      });
      return Customer.fromJson(response.data as Map<String, dynamic>);
    });
  }

  Future<Map<String, dynamic>> getCustomerDetail(String id) async {
    final response = await _dio.get('/customers/$id');
    return response.data as Map<String, dynamic>;
  }

  Future<Customer> updateCustomer(String id, {String? name, String? phone, String? email, String? address}) {
    return apiGuard(() async {
      final response = await _dio.patch('/customers/$id', data: {
        // An empty string for phone/email fails the backend's format
        // validators (there's no "clear this field" semantics here yet) --
        // omit rather than send blank, matching how createCustomer already
        // guards these same fields.
        if (name != null && name.isNotEmpty) 'name': name,
        if (phone != null && phone.isNotEmpty) 'phone': phone,
        if (email != null && email.isNotEmpty) 'email': email,
        if (address != null && address.isNotEmpty) 'address': address,
      });
      return Customer.fromJson(response.data as Map<String, dynamic>);
    });
  }

  /// Detaches (doesn't delete) their past sales -- see the backend's
  /// `deleteCustomer` doc comment.
  Future<void> deleteCustomer(String id) {
    return apiGuard(() => _dio.delete('/customers/$id'));
  }
}

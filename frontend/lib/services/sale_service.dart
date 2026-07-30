import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../core/network/api_client.dart';
import '../models/sale.dart';
import 'auth_controller.dart';

final saleServiceProvider = Provider<SaleService>((ref) => SaleService(ref.read(dioProvider)));

final salesProvider = FutureProvider.autoDispose<List<Sale>>((ref) {
  return ref.read(saleServiceProvider).listSales();
});

class CartLine {
  const CartLine({required this.productId, required this.quantity});
  final String productId;
  final int quantity;
}

class SaleService {
  SaleService(this._dio);
  final Dio _dio;
  final _uuid = const Uuid();

  String generateClientRequestId() => _uuid.v4();

  Future<List<Sale>> listSales() async {
    final response = await _dio.get('/sales');
    return (response.data as List).map((e) => Sale.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<Sale> createSale({
    String? customerId,
    required List<CartLine> items,
    double discount = 0,
    double tax = 0,
    required PaymentMethod paymentMethod,
    required double amountPaid,
    String? clientRequestId,
  }) {
    return apiGuard(() async {
      final response = await _dio.post('/sales', data: {
        if (customerId != null) 'customerId': customerId,
        'items': items.map((i) => {'productId': i.productId, 'quantity': i.quantity}).toList(),
        'discount': discount,
        'tax': tax,
        'paymentMethod': paymentMethod.toJsonValue(),
        'amountPaid': amountPaid,
        'clientRequestId': clientRequestId ?? generateClientRequestId(),
      });
      return Sale.fromJson(response.data as Map<String, dynamic>);
    });
  }

  /// Header-only edit -- discount, tax, payment method, amount paid. Line
  /// items can't be changed after the fact; void and re-ring the bill for that.
  Future<Sale> updateSale(
    String id, {
    double? discount,
    double? tax,
    PaymentMethod? paymentMethod,
    double? amountPaid,
  }) {
    return apiGuard(() async {
      final response = await _dio.patch('/sales/$id', data: {
        if (discount != null) 'discount': discount,
        if (tax != null) 'tax': tax,
        if (paymentMethod != null) 'paymentMethod': paymentMethod.toJsonValue(),
        if (amountPaid != null) 'amountPaid': amountPaid,
      });
      return Sale.fromJson(response.data as Map<String, dynamic>);
    });
  }

  Future<void> deleteSale(String id) {
    return apiGuard(() => _dio.delete('/sales/$id'));
  }
}

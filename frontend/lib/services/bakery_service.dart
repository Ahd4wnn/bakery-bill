import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/network/api_client.dart';
import '../models/bakery_details.dart';
import 'auth_controller.dart';

final bakeryServiceProvider = Provider<BakeryService>((ref) => BakeryService(ref.read(dioProvider)));

final bakeryDetailsProvider = FutureProvider.autoDispose<BakeryDetails>((ref) {
  return ref.read(bakeryServiceProvider).getMyBakery();
});

class BakeryService {
  BakeryService(this._dio);
  final Dio _dio;

  Future<BakeryDetails> getMyBakery() async {
    final response = await _dio.get('/bakery/me');
    return BakeryDetails.fromJson(response.data as Map<String, dynamic>);
  }

  Future<BakeryDetails> updateMyBakery({
    String? name,
    String? address,
    String? phone,
    String? email,
    String? upiId,
    bool? gstEnabled,
    double? gstRate,
  }) {
    return apiGuard(() async {
      final response = await _dio.patch('/bakery/me', data: {
        if (name != null) 'name': name,
        if (address != null) 'address': address,
        if (phone != null) 'phone': phone,
        if (email != null) 'email': email,
        if (upiId != null) 'upiId': upiId,
        if (gstEnabled != null) 'gstEnabled': gstEnabled,
        if (gstRate != null) 'gstRate': gstRate,
      });
      return BakeryDetails.fromJson(response.data as Map<String, dynamic>);
    });
  }
}

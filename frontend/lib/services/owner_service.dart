import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/network/api_client.dart';
import '../models/staff_member.dart';
import 'auth_controller.dart';

final ownerServiceProvider = Provider<OwnerService>((ref) => OwnerService(ref.read(dioProvider)));

final staffProvider = FutureProvider.autoDispose<List<StaffMember>>((ref) {
  return ref.read(ownerServiceProvider).listStaff();
});

final bakeryAnalyticsProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) {
  return ref.read(ownerServiceProvider).getAnalytics();
});

class OwnerService {
  OwnerService(this._dio);
  final Dio _dio;

  Future<Map<String, dynamic>> getAnalytics() async {
    final response = await _dio.get('/owner/analytics');
    return response.data as Map<String, dynamic>;
  }

  Future<List<StaffMember>> listStaff() async {
    final response = await _dio.get('/owner/staff');
    return (response.data as List).map((e) => StaffMember.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<void> createStaff({
    required String name,
    required String email,
    String? phone,
    required String password,
    required String role,
  }) {
    return apiGuard(
      () => _dio.post('/owner/staff', data: {
        'name': name,
        'email': email,
        if (phone != null && phone.isNotEmpty) 'phone': phone,
        'password': password,
        'role': role,
      }),
    );
  }

  Future<void> updateStaff(String id, {String? name, String? phone}) {
    return apiGuard(
      () => _dio.patch('/owner/staff/$id', data: {
        if (name != null) 'name': name,
        if (phone != null) 'phone': phone,
      }),
    );
  }

  Future<void> setActive(String id, bool isActive) {
    return apiGuard(() => _dio.patch('/owner/staff/$id/active', data: {'isActive': isActive}));
  }

  Future<void> resetPassword(String id, String password) {
    return apiGuard(() => _dio.patch('/owner/staff/$id/password', data: {'password': password}));
  }

  Future<void> deleteStaff(String id) {
    return apiGuard(() => _dio.delete('/owner/staff/$id'));
  }
}

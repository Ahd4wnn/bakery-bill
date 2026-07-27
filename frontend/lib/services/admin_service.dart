import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/network/api_client.dart';
import '../models/admin_customer.dart';
import '../models/admin_overview.dart';
import '../models/bakery_owner.dart';
import '../models/export_format.dart';
import '../models/staff_member.dart';
import 'auth_controller.dart';

final adminServiceProvider = Provider<AdminService>((ref) => AdminService(ref.read(dioProvider)));

final ownersProvider = FutureProvider.autoDispose<List<BakeryOwner>>((ref) {
  return ref.read(adminServiceProvider).listOwners();
});

final adminOverviewProvider = FutureProvider.autoDispose<AdminOverview>((ref) {
  return ref.read(adminServiceProvider).getOverview();
});

/// Fetched lazily -- only when an owner card is expanded -- rather than
/// bundled into the owners list, so a platform with many bakeries doesn't
/// pay for every bakery's staff roster up front.
final ownerStaffProvider = FutureProvider.autoDispose.family<List<StaffMember>, String>((ref, ownerId) {
  return ref.read(adminServiceProvider).getOwnerStaff(ownerId);
});

class AdminCustomersQuery {
  const AdminCustomersQuery({this.bakeryId, this.search, this.fromDate, this.toDate});
  final String? bakeryId;
  final String? search;
  final DateTime? fromDate;
  final DateTime? toDate;

  @override
  bool operator ==(Object other) =>
      other is AdminCustomersQuery &&
      other.bakeryId == bakeryId &&
      other.search == search &&
      other.fromDate == fromDate &&
      other.toDate == toDate;

  @override
  int get hashCode => Object.hash(bakeryId, search, fromDate, toDate);
}

final adminCustomersProvider =
    FutureProvider.autoDispose.family<List<AdminCustomer>, AdminCustomersQuery>((ref, query) {
  return ref
      .read(adminServiceProvider)
      .listAllCustomers(
        bakeryId: query.bakeryId,
        search: query.search,
        fromDate: query.fromDate,
        toDate: query.toDate,
      );
});

class AdminService {
  AdminService(this._dio);
  final Dio _dio;

  Future<List<BakeryOwner>> listOwners() async {
    final response = await _dio.get('/admin/owners');
    return (response.data as List).map((e) => BakeryOwner.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<void> createOwner({
    required String name,
    required String email,
    String? phone,
    required String password,
    required String bakeryName,
    String? bakeryAddress,
    String? bakeryPhone,
    String? bakeryEmail,
  }) {
    return apiGuard(
      () => _dio.post('/admin/owners', data: {
        'name': name,
        'email': email,
        if (phone != null && phone.isNotEmpty) 'phone': phone,
        'password': password,
        'bakeryName': bakeryName,
        if (bakeryAddress != null && bakeryAddress.isNotEmpty) 'bakeryAddress': bakeryAddress,
        if (bakeryPhone != null && bakeryPhone.isNotEmpty) 'bakeryPhone': bakeryPhone,
        if (bakeryEmail != null && bakeryEmail.isNotEmpty) 'bakeryEmail': bakeryEmail,
      }),
    );
  }

  Future<void> updateOwner(
    String id, {
    String? name,
    String? phone,
    String? bakeryName,
    String? bakeryAddress,
    String? bakeryPhone,
  }) {
    return apiGuard(
      () => _dio.patch('/admin/owners/$id', data: {
        if (name != null) 'name': name,
        if (phone != null) 'phone': phone,
        if (bakeryName != null) 'bakeryName': bakeryName,
        if (bakeryAddress != null) 'bakeryAddress': bakeryAddress,
        if (bakeryPhone != null) 'bakeryPhone': bakeryPhone,
      }),
    );
  }

  Future<void> setActive(String id, bool isActive) {
    return apiGuard(() => _dio.patch('/admin/owners/$id/active', data: {'isActive': isActive}));
  }

  Future<void> resetPassword(String id, String password) {
    return apiGuard(() => _dio.patch('/admin/owners/$id/password', data: {'password': password}));
  }

  Future<void> setSubscription(String id, {bool? enforceSubscription, bool? isSubscribed}) {
    return apiGuard(
      () => _dio.patch('/admin/owners/$id/subscription', data: {
        if (enforceSubscription != null) 'enforceSubscription': enforceSubscription,
        if (isSubscribed != null) 'isSubscribed': isSubscribed,
      }),
    );
  }

  /// [bakeryIds] targets a specific set of bakeries (takes priority);
  /// [bakeryId] targets exactly one; omit both to broadcast to every bakery.
  Future<int> sendBroadcast({String? bakeryId, List<String>? bakeryIds, required String message}) {
    return apiGuard(() async {
      final response = await _dio.post('/admin/notifications/broadcast', data: {
        if (bakeryIds != null && bakeryIds.isNotEmpty) 'bakeryIds': bakeryIds
        else if (bakeryId != null) 'bakeryId': bakeryId,
        'message': message,
      });
      return response.data['sentTo'] as int;
    });
  }

  Future<void> deleteOwner(String id) {
    return apiGuard(() => _dio.delete('/admin/owners/$id'));
  }

  Future<AdminOverview> getOverview() async {
    final response = await _dio.get('/admin/overview');
    return AdminOverview.fromJson(response.data as Map<String, dynamic>);
  }

  Future<List<StaffMember>> getOwnerStaff(String ownerId) async {
    final response = await _dio.get('/admin/owners/$ownerId/staff');
    return (response.data as List).map((e) => StaffMember.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<List<AdminCustomer>> listAllCustomers({
    String? bakeryId,
    String? search,
    DateTime? fromDate,
    DateTime? toDate,
  }) async {
    final response = await _dio.get('/admin/customers', queryParameters: {
      if (bakeryId != null) 'bakeryId': bakeryId,
      if (search != null && search.isNotEmpty) 'search': search,
      if (fromDate != null) 'fromDate': _dateOnly(fromDate),
      if (toDate != null) 'toDate': _dateOnly(toDate),
    });
    return (response.data as List).map((e) => AdminCustomer.fromJson(e as Map<String, dynamic>)).toList();
  }

  /// Raw file bytes for [SharePlus] to hand off as a downloadable file, in
  /// whichever format the user picked from the export dialog.
  Future<List<int>> exportCustomers({
    String? bakeryId,
    String? search,
    DateTime? fromDate,
    DateTime? toDate,
    required ExportFormat format,
  }) {
    return apiGuard(() async {
      final response = await _dio.get<List<int>>(
        '/admin/customers/export',
        queryParameters: {
          if (bakeryId != null) 'bakeryId': bakeryId,
          if (search != null && search.isNotEmpty) 'search': search,
          if (fromDate != null) 'fromDate': _dateOnly(fromDate),
          if (toDate != null) 'toDate': _dateOnly(toDate),
          'format': format.name,
        },
        options: Options(responseType: ResponseType.bytes),
      );
      return response.data!;
    });
  }

  Future<List<int>> exportOwners({String? search, bool? isActive, required ExportFormat format}) {
    return apiGuard(() async {
      final response = await _dio.get<List<int>>(
        '/admin/owners/export',
        queryParameters: {
          if (search != null && search.isNotEmpty) 'search': search,
          if (isActive != null) 'isActive': isActive.toString(),
          'format': format.name,
        },
        options: Options(responseType: ResponseType.bytes),
      );
      return response.data!;
    });
  }

  String _dateOnly(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
}

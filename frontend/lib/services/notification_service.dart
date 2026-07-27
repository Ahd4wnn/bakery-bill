import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/network/api_client.dart';
import '../models/app_notification.dart';
import 'auth_controller.dart';

final notificationServiceProvider =
    Provider<NotificationService>((ref) => NotificationService(ref.read(dioProvider)));

final notificationsProvider = FutureProvider.autoDispose<List<AppNotification>>((ref) {
  return ref.read(notificationServiceProvider).listNotifications();
});

class NotificationService {
  NotificationService(this._dio);
  final Dio _dio;

  Future<List<AppNotification>> listNotifications() async {
    final response = await _dio.get('/notifications');
    return (response.data as List).map((e) => AppNotification.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<void> markRead(String id) {
    return apiGuard(() => _dio.patch('/notifications/$id/read'));
  }
}

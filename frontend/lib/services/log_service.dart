import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/network/api_client.dart';
import '../models/error_log.dart';
import 'auth_controller.dart';

final logServiceProvider = Provider<LogService>((ref) => LogService(ref.read(dioProvider)));

final errorLogsProvider = FutureProvider.autoDispose<List<ErrorLogEntry>>((ref) {
  return ref.read(logServiceProvider).listLogs();
});

class LogService {
  LogService(this._dio);
  final Dio _dio;

  Future<List<ErrorLogEntry>> listLogs() async {
    final response = await _dio.get('/logs');
    return (response.data as List).map((e) => ErrorLogEntry.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<void> clearLogs() {
    return apiGuard(() => _dio.delete('/logs'));
  }

  /// Fire-and-forget global error reporting — failures here must never surface to the user.
  Future<void> reportClientError(String message, {String? stack}) async {
    try {
      await _dio.post('/logs/client-error', data: {
        'message': message,
        if (stack != null) 'stack': stack,
      });
    } catch (_) {
      // intentionally swallowed
    }
  }
}

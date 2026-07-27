import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/network/api_client.dart';
import 'auth_controller.dart';

final supportServiceProvider = Provider<SupportService>((ref) => SupportService(ref.read(dioProvider)));

class ChatTurn {
  const ChatTurn({required this.role, required this.text});
  final String role; // 'user' | 'model'
  final String text;

  Map<String, dynamic> toJson() => {'role': role, 'text': text};
}

class SupportService {
  SupportService(this._dio);
  final Dio _dio;

  Future<String> ask(String message, List<ChatTurn> history) {
    return apiGuard(() async {
      final response = await _dio.post('/support/chat', data: {
        'message': message,
        'history': history.map((h) => h.toJson()).toList(),
      });
      return response.data['reply'] as String;
    });
  }
}

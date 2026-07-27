import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Base URL for the backend API. Local dev default; override with
/// --dart-define=API_BASE_URL=https://your-host when building for release.
const _apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://localhost:4000',
);

const _secureStorage = FlutterSecureStorage();
const _accessTokenKey = 'access_token';
const _refreshTokenKey = 'refresh_token';

final secureStorageProvider = Provider<FlutterSecureStorage>((ref) => _secureStorage);

final dioProvider = Provider<Dio>((ref) {
  final dio = Dio(BaseOptions(baseUrl: _apiBaseUrl));

  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) async {
        final token = await _secureStorage.read(key: _accessTokenKey);
        if (token != null) {
          options.headers['Authorization'] = 'Bearer $token';
        }
        handler.next(options);
      },
      onError: (error, handler) async {
        final isAuthRoute = error.requestOptions.path.startsWith('/auth/');
        if (error.response?.statusCode == 401 && !isAuthRoute) {
          final refreshed = await _tryRefresh(dio);
          if (refreshed != null) {
            error.requestOptions.headers['Authorization'] = 'Bearer $refreshed';
            try {
              final response = await dio.fetch(error.requestOptions);
              handler.resolve(response);
              return;
            } catch (_) {
              // fall through to original error
            }
          }
        }
        handler.next(error);
      },
    ),
  );

  return dio;
});

Future<String?> _tryRefresh(Dio dio) async {
  final refreshToken = await _secureStorage.read(key: _refreshTokenKey);
  if (refreshToken == null) return null;
  try {
    final response = await dio.post('/auth/refresh', data: {'refreshToken': refreshToken});
    final newAccessToken = response.data['accessToken'] as String;
    await _secureStorage.write(key: _accessTokenKey, value: newAccessToken);
    return newAccessToken;
  } catch (_) {
    return null;
  }
}

Future<void> saveTokens({required String accessToken, required String refreshToken}) async {
  await _secureStorage.write(key: _accessTokenKey, value: accessToken);
  await _secureStorage.write(key: _refreshTokenKey, value: refreshToken);
}

Future<void> clearTokens() async {
  await _secureStorage.delete(key: _accessTokenKey);
  await _secureStorage.delete(key: _refreshTokenKey);
}

Future<bool> hasStoredSession() async {
  return (await _secureStorage.read(key: _accessTokenKey)) != null;
}

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../core/network/api_client.dart';
import '../models/app_user.dart';

/// The OAuth 2.0 Web Client ID from Google Cloud Console -- same value the
/// backend checks as `GOOGLE_CLIENT_ID` (see backend/.env.example). Supplied
/// at build/run time so no code change is needed once real credentials
/// exist, e.g. `flutter run --dart-define=GOOGLE_CLIENT_ID=xxxx.apps.googleusercontent.com`.
/// Empty until then, which `google_sign_in` treats as "use platform default"
/// on Android/iOS -- but note web sign-in additionally needs the client ID
/// in a <meta name="google-signin-client_id"> tag in web/index.html (see
/// DEPLOYMENT.md).
const _googleClientId = String.fromEnvironment('GOOGLE_CLIENT_ID');

/// Thrown when a brand-new Google account still needs bakery details before
/// the backend can finish self-registering it (mirrors the `422
/// NEEDS_BAKERY_DETAILS` response from `POST /auth/google`).
class NeedsBakeryDetailsException implements Exception {
  NeedsBakeryDetailsException({required this.idToken, required this.name, required this.email});
  final String idToken;
  final String? name;
  final String? email;
}

class ApiException implements Exception {
  ApiException(this.message, {this.isConnectivityError = false});
  final String message;
  /// True when the request never reached the server (no response at all) --
  /// as opposed to the server responding with a real rejection.
  final bool isConnectivityError;

  @override
  String toString() => message;
}

Future<T> apiGuard<T>(Future<T> Function() action) async {
  try {
    return await action();
  } on DioException catch (e) {
    throw apiExceptionFromDio(e);
  }
}

/// Shared with [AuthController.continueWithGoogle], which needs to inspect
/// the raw [DioException] itself (to special-case the "needs bakery
/// details" response) before falling back to this generic conversion.
ApiException apiExceptionFromDio(DioException e) {
  if (e.response == null) {
    return ApiException('Could not reach the server. Check your connection.', isConnectivityError: true);
  }
  final data = e.response?.data;
  if (data is Map) {
    final error = data['error'];
    if (error is String) return ApiException(error);
    // Zod's `.flatten()` shape ({formErrors, fieldErrors}) from a 400
    // response -- surface the actual field problem instead of a generic
    // message, e.g. "email: Invalid email" instead of swallowing it.
    if (error is Map) {
      final message = _flattenValidationError(error);
      if (message != null) return ApiException(message);
    }
  }
  return ApiException('Something went wrong. Please try again.');
}

String? _flattenValidationError(Map error) {
  final messages = <String>[];
  final fieldErrors = error['fieldErrors'];
  if (fieldErrors is Map) {
    for (final entry in fieldErrors.entries) {
      final issues = entry.value;
      if (issues is List && issues.isNotEmpty) {
        messages.add('${entry.key}: ${issues.join(', ')}');
      }
    }
  }
  final formErrors = error['formErrors'];
  if (formErrors is List && formErrors.isNotEmpty) {
    messages.addAll(formErrors.map((e) => e.toString()));
  }
  return messages.isEmpty ? null : messages.join('; ');
}

enum AuthStatus { unknown, loggedOut, loggedIn }

class AuthState {
  const AuthState({required this.status, this.user});
  final AuthStatus status;
  final AppUser? user;

  static const unknown = AuthState(status: AuthStatus.unknown);
  static const loggedOut = AuthState(status: AuthStatus.loggedOut);
}

class AuthController extends StateNotifier<AuthState> {
  AuthController(this._dio) : super(AuthState.unknown) {
    _restoreSession();
  }

  final Dio _dio;
  final _googleSignIn = GoogleSignIn(
    scopes: const ['email'],
    // `serverClientId` is what makes Android/iOS mint an ID token our
    // backend can verify (audienced to this client) rather than just an
    // access token; `clientId` covers Web. Both point at the same Web
    // Client ID -- see the comment on [_googleClientId] above.
    clientId: _googleClientId.isEmpty ? null : _googleClientId,
    serverClientId: _googleClientId.isEmpty ? null : _googleClientId,
  );

  Future<void> _restoreSession() async {
    if (!await hasStoredSession()) {
      state = AuthState.loggedOut;
      return;
    }
    try {
      final response = await _dio.get('/auth/me');
      state = AuthState(status: AuthStatus.loggedIn, user: AppUser.fromJson(response.data as Map<String, dynamic>));
    } catch (_) {
      await clearTokens();
      state = AuthState.loggedOut;
    }
  }

  Future<void> login(String email, String password) async {
    await apiGuard(() async {
      final response = await _dio.post('/auth/login', data: {'email': email, 'password': password});
      final data = response.data as Map<String, dynamic>;
      await saveTokens(accessToken: data['accessToken'] as String, refreshToken: data['refreshToken'] as String);
      state = AuthState(status: AuthStatus.loggedIn, user: AppUser.fromJson(data['user'] as Map<String, dynamic>));
    });
  }

  Future<void> register({
    required String name,
    required String email,
    required String password,
    String? phone,
    required String bakeryName,
  }) async {
    await apiGuard(() async {
      final response = await _dio.post('/auth/register', data: {
        'name': name,
        'email': email,
        'password': password,
        if (phone != null && phone.isNotEmpty) 'phone': phone,
        'bakeryName': bakeryName,
      });
      final data = response.data as Map<String, dynamic>;
      await saveTokens(accessToken: data['accessToken'] as String, refreshToken: data['refreshToken'] as String);
      state = AuthState(status: AuthStatus.loggedIn, user: AppUser.fromJson(data['user'] as Map<String, dynamic>));
    });
  }

  /// Step 1 of "Continue with Google" -- shows the native account picker.
  /// Returns null if the user backs out (not an error). Without a real
  /// Client ID configured, `google_sign_in_web`'s underlying JS SDK can hang
  /// indefinitely instead of rejecting -- a timeout turns that into a clear,
  /// recoverable error instead of a permanently-disabled button.
  Future<GoogleSignInAccount?> beginGoogleSignIn() {
    return _googleSignIn.signIn().timeout(
      const Duration(seconds: 20),
      onTimeout: () => throw ApiException(
        'Google sign-in isn\'t available right now. Please use email/password instead.',
      ),
    );
  }

  /// Step 2 -- exchanges the Google ID token for our own session. For a
  /// known Google account (or an existing email it can link to), this logs
  /// straight in. For a brand-new email with no [bakeryName] yet, the
  /// backend responds 422 and this throws [NeedsBakeryDetailsException] so
  /// the UI can collect just the bakery name and retry.
  Future<void> continueWithGoogle({
    required String idToken,
    String? bakeryName,
    String? bakeryAddress,
    String? bakeryPhone,
    String? bakeryEmail,
    String? googleName,
    String? googleEmail,
  }) async {
    try {
      final response = await _dio.post('/auth/google', data: {
        'idToken': idToken,
        if (bakeryName != null && bakeryName.isNotEmpty) 'bakeryName': bakeryName,
        if (bakeryAddress != null && bakeryAddress.isNotEmpty) 'bakeryAddress': bakeryAddress,
        if (bakeryPhone != null && bakeryPhone.isNotEmpty) 'bakeryPhone': bakeryPhone,
        if (bakeryEmail != null && bakeryEmail.isNotEmpty) 'bakeryEmail': bakeryEmail,
      });
      final data = response.data as Map<String, dynamic>;
      await saveTokens(accessToken: data['accessToken'] as String, refreshToken: data['refreshToken'] as String);
      state = AuthState(status: AuthStatus.loggedIn, user: AppUser.fromJson(data['user'] as Map<String, dynamic>));
    } on DioException catch (e) {
      final data = e.response?.data;
      if (e.response?.statusCode == 422 && data is Map && data['error'] == 'NEEDS_BAKERY_DETAILS') {
        throw NeedsBakeryDetailsException(idToken: idToken, name: googleName, email: googleEmail);
      }
      throw apiExceptionFromDio(e);
    }
  }

  Future<void> logout() async {
    await clearTokens();
    // The app's own session is what actually gates access -- flip this
    // first so the UI responds immediately. Google's own sign-out is just
    // best-effort cleanup (e.g. so the account picker doesn't silently
    // auto-select last time's account); without a configured Client ID,
    // `isSignedIn()` can hang indefinitely instead of resolving false, which
    // must never block the user from getting logged out.
    state = AuthState.loggedOut;
    try {
      if (await _googleSignIn.isSignedIn()) await _googleSignIn.signOut();
    } catch (_) {
      // Best-effort only -- already logged out of our own session above.
    }
  }
}

final authControllerProvider = StateNotifierProvider<AuthController, AuthState>((ref) {
  return AuthController(ref.read(dioProvider));
});

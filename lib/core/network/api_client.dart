import 'dart:async';
import 'package:dio/dio.dart';
import '../constants/api_constants.dart';
import '../storage/secure_storage.dart';

/// Single shared HTTP client. Attaches the session token and reports
/// server-side session revocation (401) so the app can sign the user out.
class ApiClient {
  ApiClient._internal() {
    dio = Dio(
      BaseOptions(
        baseUrl: ApiConstants.baseUrl,
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 15),
        sendTimeout: const Duration(seconds: 10),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ),
    );

    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await SecureStorageService.instance.getToken();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onError: (DioException e, handler) async {
          final isLogin = e.requestOptions.path == ApiConstants.login;
          if (e.response?.statusCode == 401 && !isLogin) {
            await SecureStorageService.instance.clearAll();
            _unauthorized.add(null);
          }
          handler.next(e);
        },
      ),
    );
  }

  static final ApiClient instance = ApiClient._internal();
  factory ApiClient() => instance;

  late final Dio dio;

  static final StreamController<void> _unauthorized = StreamController<void>.broadcast();

  /// Fires when the server rejects the session (expired, revoked, or signed in elsewhere).
  static Stream<void> get onUnauthorized => _unauthorized.stream;

  /// Extracts the server's user-facing message from an error.
  static String messageOf(Object error, [String fallback = 'Something went wrong. Please try again.']) {
    if (error is DioException) {
      final data = error.response?.data;
      if (data is Map && data['message'] is String) return data['message'] as String;
      switch (error.type) {
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.receiveTimeout:
        case DioExceptionType.sendTimeout:
          return 'The server is taking too long to respond. Check your connection.';
        case DioExceptionType.connectionError:
          return 'No internet connection.';
        default:
          return fallback;
      }
    }
    return error.toString().replaceAll('Exception: ', '');
  }

  static String? errorCodeOf(Object error) {
    if (error is DioException) {
      final data = error.response?.data;
      if (data is Map && data['error_code'] is String) return data['error_code'] as String;
    }
    return null;
  }
}

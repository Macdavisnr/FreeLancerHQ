import 'package:dio/dio.dart';
import 'token_storage.dart';

/// Any non-2xx answer. `message` is the server's { error } text, ready to show the user.
class ApiException implements Exception {
  ApiException(this.status, this.message);
  final int status; // 0 = never reached the server
  final String message;

  @override
  String toString() => message;
}

/// The Dart twin of src/lib/api.ts: base URL, auth header, and { error } -> ApiException.
class ApiClient {
  /// [adapter] replaces the network layer (tests use a fake one).
  ApiClient({required String baseUrl, required this.tokens, HttpClientAdapter? adapter})
      : _dio = Dio(BaseOptions(
          baseUrl: '$baseUrl/api',
          connectTimeout: const Duration(seconds: 10),
          receiveTimeout: const Duration(seconds: 20),
        )) {
    if (adapter != null) _dio.httpClientAdapter = adapter;
    // Runs before every request: attach "Authorization: Bearer <token>" if we have one.
    _dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) async {
        final token = await tokens.read();
        if (token != null) options.headers['Authorization'] = 'Bearer $token';
        handler.next(options);
      },
    ));
  }

  final Dio _dio;
  final TokenStorage tokens;

  /// Called on any 401, e.g. the password was changed on the web (token_version bumped).
  void Function()? onUnauthorized;

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) =>
      _send(() => _dio.get(path, queryParameters: query));
  Future<dynamic> post(String path, [Object? body]) => _send(() => _dio.post(path, data: body));
  Future<dynamic> put(String path, [Object? body]) => _send(() => _dio.put(path, data: body));
  Future<dynamic> patch(String path, [Object? body]) => _send(() => _dio.patch(path, data: body));
  Future<dynamic> delete(String path) => _send(() => _dio.delete(path));

  Future<dynamic> _send(Future<Response> Function() call) async {
    try {
      final response = await call();
      return response.data;
    } on DioException catch (e) {
      final response = e.response;
      if (response == null) {
        throw ApiException(0, 'Cannot reach the server. Check your internet connection.');
      }
      final status = response.statusCode ?? 0;
      if (status == 401) onUnauthorized?.call();
      final data = response.data;
      final message = data is Map && data['error'] is String ? data['error'] as String : 'Something went wrong.';
      throw ApiException(status, message);
    }
  }
}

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
  ApiClient({required this.baseUrl, required this.tokens, HttpClientAdapter? adapter})
      : _dio = Dio(BaseOptions(
          baseUrl: '$baseUrl/api',
          connectTimeout: const Duration(seconds: 10),
          receiveTimeout: const Duration(seconds: 20),
        )) {
    if (adapter != null) {
      _dio.httpClientAdapter = adapter;
      _storage.httpClientAdapter = adapter;
    }
    // Runs before every request: attach "Authorization: Bearer <token>" if we have one.
    _dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) async {
        final token = await tokens.read();
        if (token != null) options.headers['Authorization'] = 'Bearer $token';
        handler.next(options);
      },
    ));
  }

  final String baseUrl;
  final Dio _dio;
  final TokenStorage tokens;

  /// For file storage links (uploads and downloads): NO login token, because in production
  /// those links point at the storage bucket, another site that must never see it.
  final Dio _storage = Dio(BaseOptions(
    connectTimeout: const Duration(seconds: 10),
    receiveTimeout: const Duration(minutes: 2),
    sendTimeout: const Duration(minutes: 2),
  ));

  /// A link from the API as a full address. Cloud storage links are already full; the local
  /// development server's are paths like "/api/files/...", on the API's own address.
  Uri resolve(String link) => Uri.parse('$baseUrl/').resolve(link);

  /// PUTs [bytes] to a presigned upload link with exactly the [contentType] it was signed for.
  Future<void> putFile(String link, List<int> bytes, String contentType) => _sendFile(() => _storage.putUri(
        resolve(link),
        data: Stream.value(bytes),
        options: Options(contentType: contentType, headers: {Headers.contentLengthHeader: bytes.length}),
      ));

  /// Downloads a file from a presigned link.
  Future<List<int>> getFile(String link) async {
    final response = await _sendFile(() => _storage.getUri<List<int>>(resolve(link), options: Options(responseType: ResponseType.bytes)));
    return response.data ?? const [];
  }

  Future<Response> _sendFile(Future<Response> Function() call) async {
    try {
      return await call();
    } on DioException catch (e) {
      if (e.response == null) throw ApiException(0, 'The transfer failed. Check your connection and try again.');
      throw ApiException(e.response!.statusCode ?? 0, 'The transfer failed. Please try again.');
    }
  }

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

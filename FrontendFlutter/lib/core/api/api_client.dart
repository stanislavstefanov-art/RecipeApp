import 'package:dio/dio.dart';

import 'api_exceptions.dart';

/// Emulator → host machine by default; override with --dart-define=API_BASE_URL=...
const apiBaseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: 'http://10.0.2.2:5106');

/// Thin JSON client: bearer token, long timeouts (the free database can take a while to wake), typed errors.
class ApiClient {
  ApiClient({required String baseUrl, required Future<String?> Function() tokenProvider, Dio? dio})
      : _dio = dio ??
            Dio(BaseOptions(
              baseUrl: baseUrl,
              connectTimeout: const Duration(seconds: 30),
              receiveTimeout: const Duration(seconds: 90),
              sendTimeout: const Duration(seconds: 30),
            )) {
    _dio.interceptors.add(InterceptorsWrapper(onRequest: (options, handler) async {
      final token = await tokenProvider();
      if (token != null) options.headers['Authorization'] = 'Bearer $token';
      handler.next(options);
    }));
  }

  final Dio _dio;

  Future<Object?> getJson(String path, {Map<String, Object?>? query}) =>
      _send(() => _dio.get<Object?>(path, queryParameters: query));

  /// The response body exactly as sent (no JSON parsing), for files that are handed on untouched.
  Future<String> getRaw(String path, {Map<String, Object?>? query}) async {
    final body = await _send(() => _dio.get<String>(
          path,
          queryParameters: query,
          options: Options(responseType: ResponseType.plain),
        ));
    return body as String? ?? '';
  }

  Future<Object?> postJson(String path, Object body, {Map<String, String>? headers}) =>
      _send(() => _dio.post<Object?>(path, data: body, options: Options(headers: headers)));

  Future<Object?> putJson(String path, Object body, {Map<String, String>? headers}) =>
      _send(() => _dio.put<Object?>(path, data: body, options: Options(headers: headers)));

  /// One file as multipart/form-data under [field].
  Future<Object?> postMultipart(
    String path, {
    required String field,
    required List<int> bytes,
    required String filename,
    required String contentType,
  }) =>
      _send(() => _dio.post<Object?>(
            path,
            data: FormData.fromMap({
              field: MultipartFile.fromBytes(bytes, filename: filename, contentType: DioMediaType.parse(contentType)),
            }),
          ));

  Future<Object?> deleteJson(String path, {Map<String, String>? headers}) =>
      _send(() => _dio.delete<Object?>(path, options: Options(headers: headers)));

  Future<Object?> _send(Future<Response<Object?>> Function() call) async {
    try {
      return (await call()).data;
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }
}

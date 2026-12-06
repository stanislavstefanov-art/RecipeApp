import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipes_flutter/core/api/api_exceptions.dart';

DioException _withResponse(int status, {Object? data, Map<String, List<String>> headers = const {}}) {
  final options = RequestOptions(path: '/x');
  return DioException(
    requestOptions: options,
    response: Response(requestOptions: options, statusCode: status, data: data, headers: Headers.fromMap(headers)),
  );
}

void main() {
  test('no response maps to NetworkException', () {
    final e = DioException(requestOptions: RequestOptions(path: '/x'), type: DioExceptionType.connectionError);
    expect(mapDioException(e), isA<NetworkException>());
  });

  test('401 keeps the problem code', () {
    final mapped = mapDioException(_withResponse(401, data: {'code': 'InvalidCredentials'}));
    expect(mapped, isA<UnauthorizedException>().having((e) => e.code, 'code', 'InvalidCredentials'));
  });

  test('503 reads Retry-After seconds', () {
    final mapped = mapDioException(_withResponse(503, headers: {'retry-after': ['30']}));
    expect(mapped,
        isA<ServerUnavailableException>().having((e) => e.retryAfter, 'retryAfter', const Duration(seconds: 30)));
  });

  test('400 validation problem carries field errors', () {
    final mapped = mapDioException(_withResponse(400, data: {
      'title': 'One or more validation errors occurred.',
      'errors': {
        'Email': ['Invalid email'],
      },
    }));
    expect(
        mapped,
        isA<ApiProblemException>()
            .having((e) => e.statusCode, 'status', 400)
            .having((e) => e.validationErrors['Email'], 'errors', ['Invalid email']));
  });

  test('404 with code maps to ApiProblemException', () {
    final mapped = mapDioException(_withResponse(404, data: {'code': 'Recipe.NotFound', 'detail': 'gone'}));
    expect(mapped, isA<ApiProblemException>().having((e) => e.code, 'code', 'Recipe.NotFound'));
  });
}

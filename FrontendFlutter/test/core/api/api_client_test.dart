import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipes_flutter/core/api/api_client.dart';
import 'package:recipes_flutter/core/api/api_exceptions.dart';

class _RecordingAdapter implements HttpClientAdapter {
  RequestOptions? last;
  int status = 204;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    last = options;
    return ResponseBody.fromString(status == 204 ? '' : '{}', status, headers: {
      Headers.contentTypeHeader: ['application/json'],
    });
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late _RecordingAdapter adapter;
  late ApiClient client;

  setUp(() {
    adapter = _RecordingAdapter();
    final dio = Dio(BaseOptions(baseUrl: 'http://x'))..httpClientAdapter = adapter;
    client = ApiClient(baseUrl: 'http://x', tokenProvider: () async => 'tok', dio: dio);
  });

  test('putJson sends a PUT with the bearer token and JSON body', () async {
    await client.putJson('/api/recipes/1', {'name': 'A'});

    expect(adapter.last!.method, 'PUT');
    expect(adapter.last!.headers['Authorization'], 'Bearer tok');
    expect(jsonDecode(adapter.last!.data is String ? adapter.last!.data as String : jsonEncode(adapter.last!.data)), {'name': 'A'});
  });

  test('postJson passes extra headers such as Idempotency-Key', () async {
    await client.postJson('/api/recipes/1/ingredients', {'name': 'Salt'}, headers: {'Idempotency-Key': 'k-1'});

    expect(adapter.last!.method, 'POST');
    expect(adapter.last!.headers['Idempotency-Key'], 'k-1');
  });

  test('a 409 is thrown as a typed ApiProblemException', () async {
    adapter.status = 409;

    expect(
      () => client.putJson('/api/recipes/1', {'name': 'A'}),
      throwsA(isA<ApiProblemException>().having((e) => e.statusCode, 'status', 409)),
    );
  });
}

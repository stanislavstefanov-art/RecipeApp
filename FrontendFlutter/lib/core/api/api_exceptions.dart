import 'package:dio/dio.dart';

/// Everything the API layer throws. Screens turn these into text with `errorMessage`.
sealed class ApiException implements Exception {
  const ApiException();
}

/// No response at all: offline, DNS, timeout.
class NetworkException extends ApiException {
  const NetworkException();
}

/// 401. [code] is the backend problem code (e.g. `InvalidCredentials`) when one was sent.
class UnauthorizedException extends ApiException {
  const UnauthorizedException({this.code});

  final String? code;
}

/// 502/503/504 — typically the free Azure SQL database waking up.
class ServerUnavailableException extends ApiException {
  const ServerUnavailableException({this.retryAfter});

  final Duration? retryAfter;
}

/// Any other non-2xx answer, carrying the ProblemDetails fields the backend sends.
class ApiProblemException extends ApiException {
  const ApiProblemException({
    required this.statusCode,
    this.code,
    this.detail,
    this.validationErrors = const {},
  });

  final int statusCode;
  final String? code;
  final String? detail;
  final Map<String, List<String>> validationErrors;
}

ApiException mapDioException(DioException e) {
  final response = e.response;
  if (response == null) return const NetworkException();

  final status = response.statusCode ?? 0;
  String? code;
  String? detail;
  final validationErrors = <String, List<String>>{};
  final body = response.data;
  if (body is Map) {
    code = body['code'] as String?;
    detail = (body['detail'] ?? body['title']) as String?;
    final errors = body['errors'];
    if (errors is Map) {
      errors.forEach((key, value) {
        if (value is List) validationErrors['$key'] = [for (final v in value) '$v'];
      });
    }
  }

  return switch (status) {
    401 => UnauthorizedException(code: code),
    502 || 503 || 504 => ServerUnavailableException(retryAfter: _retryAfter(response.headers.value('retry-after'))),
    _ => ApiProblemException(statusCode: status, code: code, detail: detail, validationErrors: validationErrors),
  };
}

Duration? _retryAfter(String? value) {
  final seconds = int.tryParse(value?.trim() ?? '');
  return seconds == null ? null : Duration(seconds: seconds);
}

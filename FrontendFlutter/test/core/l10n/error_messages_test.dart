import 'package:flutter_test/flutter_test.dart';
import 'package:recipes_flutter/core/api/api_exceptions.dart';
import 'package:recipes_flutter/core/l10n/app_localizations_en.dart';
import 'package:recipes_flutter/core/l10n/error_messages.dart';

void main() {
  final l10n = AppLocalizationsEn();

  test('known codes are translated', () {
    expect(errorMessage(l10n, const UnauthorizedException(code: 'InvalidCredentials')), 'Wrong email or password.');
    expect(errorMessage(l10n, const ApiProblemException(statusCode: 409, code: 'EmailExists')),
        'An account with this email already exists.');
  });

  test('validation errors show the first message', () {
    expect(
      errorMessage(
          l10n,
          const ApiProblemException(statusCode: 400, validationErrors: {
            'Email': ['Bad email'],
          })),
      'Bad email',
    );
  });

  test('unknown server text falls through raw', () {
    expect(errorMessage(l10n, const ApiProblemException(statusCode: 500, detail: 'Boom')), 'Boom');
  });

  test('network and waking', () {
    expect(errorMessage(l10n, const NetworkException()), l10n.errorsNetwork);
    expect(errorMessage(l10n, const ServerUnavailableException()), l10n.errorsServerWaking);
  });
}

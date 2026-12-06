import 'package:flutter_test/flutter_test.dart';
import 'package:recipes_flutter/core/l10n/app_localizations_en.dart';
import 'package:recipes_flutter/features/auth/logic/auth_validators.dart';

void main() {
  final l10n = AppLocalizationsEn();

  test('required', () {
    expect(validateRequired(l10n, ' '), l10n.validationRequired);
    expect(validateRequired(l10n, 'x'), isNull);
  });

  test('email accepts demo@local and rejects garbage', () {
    expect(validateEmail(l10n, 'demo@local'), isNull);
    expect(validateEmail(l10n, 'nope'), l10n.validationEmail);
  });

  test('new password rules match the web apps', () {
    expect(validateNewPassword(l10n, 'abc1'), l10n.validationMinLength(8));
    expect(validateNewPassword(l10n, '12345678'), l10n.validationPasswordLetter);
    expect(validateNewPassword(l10n, 'abcdefgh'), l10n.validationPasswordDigit);
    expect(validateNewPassword(l10n, 'abcdefg1'), isNull);
  });

  test('display name max 100', () {
    expect(validateDisplayName(l10n, 'a' * 101), l10n.validationMaxLength(100));
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:recipes_flutter/core/api/api_exceptions.dart';
import 'package:recipes_flutter/core/auth/auth_api.dart';
import 'package:recipes_flutter/core/auth/auth_providers.dart';
import 'package:recipes_flutter/core/auth/session.dart';
import 'package:recipes_flutter/core/auth/session_storage.dart';
import 'package:recipes_flutter/features/auth/screens/login_screen.dart';

import '../../support/pump_app.dart';

class _MockAuthApi extends Mock implements AuthApi {}

class _NullStorage implements SessionStorage {
  @override
  Future<Session?> read() async => null;

  @override
  Future<void> write(Session session) async {}

  @override
  Future<void> clear() async {}
}

void main() {
  testWidgets('empty submit shows required errors', (tester) async {
    await pumpScreen(tester, const LoginScreen(), overrides: [
      authApiProvider.overrideWithValue(_MockAuthApi()),
      sessionStorageProvider.overrideWithValue(_NullStorage()),
    ]);

    await tester.tap(find.byKey(const Key('login-submit')));
    await tester.pump();

    expect(find.text('This field is required.'), findsNWidgets(2));
  });

  testWidgets('wrong credentials show the translated backend error', (tester) async {
    final api = _MockAuthApi();
    when(() => api.login(any(), any())).thenThrow(const UnauthorizedException(code: 'InvalidCredentials'));
    await pumpScreen(tester, const LoginScreen(), overrides: [
      authApiProvider.overrideWithValue(api),
      sessionStorageProvider.overrideWithValue(_NullStorage()),
    ]);

    await tester.enterText(find.byKey(const Key('login-email')), 'demo@local');
    await tester.enterText(find.byKey(const Key('login-password')), 'bad');
    await tester.tap(find.byKey(const Key('login-submit')));
    await tester.pumpAndSettle();

    expect(find.text('Wrong email or password.'), findsOneWidget);
  });
}

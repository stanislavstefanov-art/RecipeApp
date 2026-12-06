import 'package:flutter_test/flutter_test.dart';
import 'package:recipes_flutter/core/auth/session.dart';

void main() {
  const authResult = {
    'token': 'jwt',
    'expiresAt': '2026-12-13T10:00:00+00:00',
    'user': {'id': 'u1', 'email': 'demo@local', 'displayName': 'Demo', 'provider': 'Local'},
  };

  test('parses the backend AuthResultDto', () {
    final s = Session.fromAuthResult(authResult);
    expect(s.token, 'jwt');
    expect(s.userId, 'u1');
    expect(s.expiresAt, DateTime.utc(2026, 12, 13, 10));
  });

  test('round-trips through JSON', () {
    final s = Session.fromAuthResult(authResult);
    final copy = Session.fromJson(s.toJson());
    expect(copy.userId, s.userId);
    expect(copy.expiresAt, s.expiresAt);
  });

  test('isExpired compares with now', () {
    final s = Session.fromAuthResult(authResult);
    expect(s.isExpired(DateTime.utc(2026, 12, 13, 9)), isFalse);
    expect(s.isExpired(DateTime.utc(2026, 12, 13, 10)), isTrue);
  });
}

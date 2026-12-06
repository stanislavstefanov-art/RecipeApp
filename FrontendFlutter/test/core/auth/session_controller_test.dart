import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:recipes_flutter/core/auth/auth_api.dart';
import 'package:recipes_flutter/core/auth/auth_providers.dart';
import 'package:recipes_flutter/core/auth/session.dart';
import 'package:recipes_flutter/core/auth/session_storage.dart';

class _MockAuthApi extends Mock implements AuthApi {}

class _MemoryStorage implements SessionStorage {
  Session? stored;

  @override
  Future<Session?> read() async => stored;

  @override
  Future<void> write(Session session) async => stored = session;

  @override
  Future<void> clear() async => stored = null;
}

final _session = Session(token: 't', expiresAt: DateTime.utc(2030), userId: 'u1', email: 'a@b', displayName: 'A');

void main() {
  late _MockAuthApi api;
  late _MemoryStorage storage;
  late ProviderContainer container;

  setUp(() {
    api = _MockAuthApi();
    storage = _MemoryStorage();
    container = ProviderContainer(overrides: [
      authApiProvider.overrideWithValue(api),
      sessionStorageProvider.overrideWithValue(storage),
    ]);
  });
  tearDown(() => container.dispose());

  test('starts with the initial session', () {
    final c = ProviderContainer(overrides: [
      authApiProvider.overrideWithValue(api),
      sessionStorageProvider.overrideWithValue(storage),
      initialSessionProvider.overrideWithValue(_session),
    ]);
    addTearDown(c.dispose);
    expect(c.read(sessionProvider), _session);
  });

  test('login stores and publishes the session', () async {
    when(() => api.login('a@b', 'pw')).thenAnswer((_) async => _session);

    await container.read(sessionProvider.notifier).login('a@b', 'pw');

    expect(container.read(sessionProvider), _session);
    expect(storage.stored, _session);
  });

  test('logout clears storage and state', () async {
    storage.stored = _session;
    await container.read(sessionProvider.notifier).logout();
    expect(container.read(sessionProvider), isNull);
    expect(storage.stored, isNull);
  });
}

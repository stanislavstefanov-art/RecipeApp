import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/api_providers.dart';
import 'auth_api.dart';
import 'session.dart';
import 'session_storage.dart';

/// Overridden in main() with the real secure storage.
final sessionStorageProvider = Provider<SessionStorage>((ref) => throw UnimplementedError('override in main'));

/// The session read from storage before the first frame; overridden in main().
final initialSessionProvider = Provider<Session?>((ref) => null);

final authApiProvider = Provider<AuthApi>((ref) => AuthApi(ref.watch(apiClientProvider)));

final sessionProvider = NotifierProvider<SessionController, Session?>(SessionController.new);

class SessionController extends Notifier<Session?> {
  @override
  Session? build() => ref.read(initialSessionProvider);

  Future<void> login(String email, String password) async =>
      _store(await ref.read(authApiProvider).login(email, password));

  Future<void> register(String email, String password, String displayName) async =>
      _store(await ref.read(authApiProvider).register(email, password, displayName));

  /// Clears the token only; the user's local database stays on the device.
  Future<void> logout() async {
    await ref.read(sessionStorageProvider).clear();
    state = null;
  }

  Future<void> _store(Session session) async {
    await ref.read(sessionStorageProvider).write(session);
    state = session;
  }
}

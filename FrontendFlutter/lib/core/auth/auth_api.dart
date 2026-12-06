import '../api/api_client.dart';
import 'session.dart';

class AuthApi {
  AuthApi(this._client);

  final ApiClient _client;

  Future<Session> login(String email, String password) async => Session.fromAuthResult(
      await _client.postJson('/api/auth/login', {'email': email, 'password': password}) as Map<String, dynamic>);

  Future<Session> register(String email, String password, String displayName) async =>
      Session.fromAuthResult(await _client.postJson(
        '/api/auth/register',
        {'email': email, 'password': password, 'displayName': displayName},
      ) as Map<String, dynamic>);
}

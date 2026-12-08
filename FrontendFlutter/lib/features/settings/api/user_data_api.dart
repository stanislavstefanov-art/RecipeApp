import '../../../core/api/api_client.dart';

/// "Clear all my data": deletes the signed-in user's recipes, people, households, meal plans, shopping lists and
/// expenses on the server (the account itself stays). Needs a connection; it is never queued.
abstract interface class UserDataApi {
  Future<void> clearAll();
}

class HttpUserDataApi implements UserDataApi {
  HttpUserDataApi(this._client);

  final ApiClient _client;

  @override
  Future<void> clearAll() async {
    await _client.deleteJson('/api/user/data');
  }
}

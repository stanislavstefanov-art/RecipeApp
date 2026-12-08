import 'package:shared_preferences/shared_preferences.dart';

import '../api/api_client.dart';

/// Which person (if any) the signed-in user is linked to: it is who is ticked by default as having cooked.
abstract interface class UserPersonLookup {
  Future<String?> personId();
}

/// Asks `GET /api/user/me` and remembers the answer on the device, so offline the last known answer is used.
class CachedUserPersonLookup implements UserPersonLookup {
  CachedUserPersonLookup(this._client, this._prefs, this._userId);

  final ApiClient _client;
  final SharedPreferences _prefs;
  final String _userId;

  String get _key => 'profile.personId.$_userId';

  @override
  Future<String?> personId() async {
    final cached = _prefs.getString(_key); // '' = known to have no person
    if (cached != null) {
      _refresh(); // for next time; not waited for
      return cached.isEmpty ? null : cached;
    }
    return _refresh().timeout(const Duration(seconds: 2), onTimeout: () => null);
  }

  Future<String?> _refresh() async {
    try {
      final json = await _client.getJson('/api/user/me') as Map<String, dynamic>;
      final id = json['personId'] as String?;
      await _prefs.setString(_key, id ?? '');
      return id;
    } catch (_) {
      return null;
    }
  }
}

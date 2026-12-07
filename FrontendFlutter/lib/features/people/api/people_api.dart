import '../../../core/api/api_client.dart';

class NewPerson {
  const NewPerson({
    required this.name,
    required this.householdId,
    required this.dateOfBirth,
    required this.gender,
    this.dietaryPreferences = const [],
    this.healthConcerns = const [],
    this.notes,
  });

  final String name;
  final String householdId;

  /// `yyyy-MM-dd`.
  final String dateOfBirth;
  final int gender;
  final List<int> dietaryPreferences;
  final List<int> healthConcerns;
  final String? notes;
}

/// Setting up households and people. These need a connection (they are not queued); the app is brought up to date by a
/// sync afterwards.
abstract interface class PeopleApi {
  Future<void> createHousehold(String name);

  Future<void> deleteHousehold(String householdId);

  Future<void> createPerson(NewPerson person);

  Future<void> deletePerson(String personId);

  Future<void> addMember(String householdId, String personId);
}

class HttpPeopleApi implements PeopleApi {
  HttpPeopleApi(this._client);

  final ApiClient _client;

  @override
  Future<void> createHousehold(String name) async {
    await _client.postJson('/api/households', {'name': name});
  }

  @override
  Future<void> deleteHousehold(String householdId) async {
    await _client.deleteJson('/api/households/$householdId');
  }

  @override
  Future<void> createPerson(NewPerson p) async {
    await _client.postJson('/api/persons', {
      'name': p.name,
      'householdId': p.householdId,
      'dateOfBirth': p.dateOfBirth,
      'gender': p.gender,
      'dietaryPreferences': p.dietaryPreferences,
      'healthConcerns': p.healthConcerns,
      'notes': p.notes,
    });
  }

  @override
  Future<void> deletePerson(String personId) async {
    await _client.deleteJson('/api/persons/$personId');
  }

  @override
  Future<void> addMember(String householdId, String personId) async {
    await _client.postJson('/api/households/$householdId/members/$personId', {});
  }
}

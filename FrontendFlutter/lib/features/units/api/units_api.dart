import '../../../core/api/api_client.dart';

class MeasurementUnit {
  const MeasurementUnit({required this.id, required this.name, required this.abbreviation});

  factory MeasurementUnit.fromJson(Map<String, dynamic> j) => MeasurementUnit(
        id: j['id'] as String,
        name: j['name'] as String,
        abbreviation: j['abbreviation'] as String,
      );

  final String id;
  final String name;
  final String abbreviation;
}

/// The measurement units shared by everyone using the server. Managing them needs a connection (not queued).
abstract interface class UnitsApi {
  Future<List<MeasurementUnit>> list();

  Future<void> create(String name, String abbreviation);

  Future<void> delete(String id);
}

class HttpUnitsApi implements UnitsApi {
  HttpUnitsApi(this._client);

  final ApiClient _client;

  @override
  Future<List<MeasurementUnit>> list() async {
    final json = await _client.getJson('/api/units') as List<dynamic>;
    return [for (final u in json) MeasurementUnit.fromJson(u as Map<String, dynamic>)];
  }

  @override
  Future<void> create(String name, String abbreviation) async {
    await _client.postJson('/api/units', {'name': name, 'abbreviation': abbreviation});
  }

  @override
  Future<void> delete(String id) async {
    await _client.deleteJson('/api/units/$id');
  }
}

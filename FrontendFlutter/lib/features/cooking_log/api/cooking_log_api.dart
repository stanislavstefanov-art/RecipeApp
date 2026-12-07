import '../../../core/api/api_client.dart';
import 'cooking_log_dto.dart';

class CookingLogApi {
  CookingLogApi(this._client);

  final ApiClient _client;

  Future<CookingLogSyncPage> fetch({DateTime? changedSince, List<String> ids = const []}) async {
    final json = await _client.getJson('/api/cooking-log/sync', query: {
      if (changedSince != null) 'changedSince': changedSince.toUtc().toIso8601String(),
      if (ids.isNotEmpty) 'ids': ids,
    });
    return CookingLogSyncPage.fromJson(json as Map<String, dynamic>);
  }

  /// The LifeStyleBuddy activity-exchange file as JSON text (a top-level array), untouched.
  Future<String> exportLifeStyleBuddy({String? from, String? to}) async {
    final json = await _client.getRaw('/api/cooking-log/export/lifestylebuddy', query: {
      'from': ?from,
      'to': ?to,
    });
    return json;
  }
}

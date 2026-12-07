import '../../../core/api/api_client.dart';
import 'meal_plan_dto.dart';

class MealPlanSyncApi {
  MealPlanSyncApi(this._client);

  final ApiClient _client;

  Future<MealPlanSyncPage> fetch({DateTime? changedSince, List<String> ids = const []}) async {
    final json = await _client.getJson('/api/meal-plans/sync', query: {
      if (changedSince != null) 'changedSince': changedSince.toUtc().toIso8601String(),
      if (ids.isNotEmpty) 'ids': ids,
    });
    return MealPlanSyncPage.fromJson(json as Map<String, dynamic>);
  }
}

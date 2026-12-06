import '../../../core/api/api_client.dart';
import 'recipe_dto.dart';

class RecipesSyncApi {
  RecipesSyncApi(this._client);

  final ApiClient _client;

  Future<RecipeSyncPage> fetch({DateTime? changedSince, List<String> ids = const []}) async {
    final json = await _client.getJson('/api/recipes/sync', query: {
      if (changedSince != null) 'changedSince': changedSince.toUtc().toIso8601String(),
      if (ids.isNotEmpty) 'ids': ids,
    });
    return RecipeSyncPage.fromJson(json as Map<String, dynamic>);
  }
}

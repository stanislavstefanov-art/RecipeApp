import '../../../core/api/api_client.dart';

/// Filling a shopping list from a recipe or a whole meal plan. The server works out and merges the ingredients, so this
/// needs a connection (it is not queued); the list is brought up to date by a sync afterwards.
abstract interface class ListFillApi {
  Future<void> addRecipe(String listId, String recipeId);

  /// Fills the list from a meal plan. Uses the server's regenerate route, like the web: it first removes what this plan
  /// added earlier, so running it again never doubles quantities; manual items and other plans' items are kept.
  Future<void> addMealPlan(String listId, String planId);
}

class HttpListFillApi implements ListFillApi {
  HttpListFillApi(this._client);

  final ApiClient _client;

  @override
  Future<void> addRecipe(String listId, String recipeId) async {
    await _client.postJson('/api/shopping-lists/$listId/recipes/$recipeId', {});
  }

  @override
  Future<void> addMealPlan(String listId, String planId) async {
    await _client.postJson('/api/meal-plans/$planId/shopping-lists/$listId/regenerate', {});
  }
}

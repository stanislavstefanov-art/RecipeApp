import '../../../core/api/api_client.dart';
import '../../recipes/data/recipe_images.dart';
import 'ai_models.dart';

/// The server-side AI features. Every call is online only and made only when the user taps for it: the server spends
/// the owner's Anthropic tokens on each one.
abstract interface class AiApi {
  Future<ExtractedReceipt> extractReceipt(PickedImage image);

  Future<ExpenseInsight> expenseInsights({required int year, required int month});

  Future<SubstitutionSuggestion> suggestSubstitutions({required String ingredient, String? recipeContext, String? dietaryGoal});

  Future<ImportedRecipe> importFromText(String text);

  Future<ImportedRecipe> importFromUrl(String url);

  Future<RecipeCritique> critique(String recipeId);

  Future<RecipeNutrition> nutrition(String recipeId);

  Future<ScaledRecipe> scale(String recipeId, {required int from, required int to});
}

class HttpAiApi implements AiApi {
  HttpAiApi(this._client);

  final ApiClient _client;

  @override
  Future<ExtractedReceipt> extractReceipt(PickedImage image) async {
    final json = await _client.postMultipart(
      '/api/expenses/extract-receipt',
      field: 'file',
      bytes: image.bytes,
      filename: image.filename,
      contentType: image.contentType,
    );
    return ExtractedReceipt.fromJson(json as Map<String, dynamic>);
  }

  @override
  Future<ExpenseInsight> expenseInsights({required int year, required int month}) async {
    final json = await _client.getJson('/api/expenses/insights', query: {'year': year, 'month': month});
    return ExpenseInsight.fromJson(json as Map<String, dynamic>);
  }

  @override
  Future<SubstitutionSuggestion> suggestSubstitutions({required String ingredient, String? recipeContext, String? dietaryGoal}) async {
    final json = await _client.postJson('/api/recipes/suggest-substitutions', {
      'ingredientName': ingredient,
      'recipeContext': recipeContext,
      'dietaryGoal': dietaryGoal,
    });
    return SubstitutionSuggestion.fromJson(json as Map<String, dynamic>);
  }

  @override
  Future<ImportedRecipe> importFromText(String text) async =>
      ImportedRecipe.fromJson(await _client.postJson('/api/recipes/import', {'text': text}) as Map<String, dynamic>);

  @override
  Future<ImportedRecipe> importFromUrl(String url) async =>
      ImportedRecipe.fromJson(await _client.postJson('/api/recipes/import/url', {'sourceUrl': url}) as Map<String, dynamic>);

  @override
  Future<RecipeCritique> critique(String recipeId) async =>
      RecipeCritique.fromJson(await _client.postJson('/api/recipes/$recipeId/critique', {}) as Map<String, dynamic>);

  @override
  Future<RecipeNutrition> nutrition(String recipeId) async =>
      RecipeNutrition.fromJson(await _client.postJson('/api/recipes/$recipeId/analyse-nutrition', {}) as Map<String, dynamic>);

  @override
  Future<ScaledRecipe> scale(String recipeId, {required int from, required int to}) async => ScaledRecipe.fromJson(
      await _client.postJson('/api/recipes/$recipeId/scale', {'fromServings': from, 'toServings': to}) as Map<String, dynamic>);
}

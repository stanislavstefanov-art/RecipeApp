import 'package:recipes_flutter/features/ai/api/ai_api.dart';
import 'package:recipes_flutter/features/ai/api/ai_models.dart';
import 'package:recipes_flutter/features/recipes/data/recipe_images.dart';

/// Stands in for the server's AI features: answers from a script, records the calls, never touches the network.
class FakeAiApi implements AiApi {
  ExtractedReceipt? receipt;
  ExpenseInsight? insight;
  Object? error;
  SubstitutionSuggestion? substitution;
  ImportedRecipe? imported;
  final List<String> asked = [];
  int receiptCalls = 0;
  int insightCalls = 0;

  @override
  Future<ExtractedReceipt> extractReceipt(PickedImage image) async {
    receiptCalls++;
    if (error != null) throw error!;
    return receipt ?? const ExtractedReceipt();
  }

  @override
  Future<ExpenseInsight> expenseInsights({required int year, required int month}) async {
    insightCalls++;
    if (error != null) throw error!;
    return insight!;
  }

  @override
  Future<SubstitutionSuggestion> suggestSubstitutions({required String ingredient, String? recipeContext, String? dietaryGoal}) async {
    asked.add('sub:$ingredient|$recipeContext|$dietaryGoal');
    if (error != null) throw error!;
    return substitution!;
  }

  @override
  Future<ImportedRecipe> importFromText(String text) async {
    asked.add('text:$text');
    if (error != null) throw error!;
    return imported!;
  }

  @override
  Future<ImportedRecipe> importFromUrl(String url) async {
    asked.add('url:$url');
    if (error != null) throw error!;
    return imported!;
  }
}

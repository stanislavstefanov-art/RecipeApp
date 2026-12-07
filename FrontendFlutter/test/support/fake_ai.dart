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
  RecipeCritique? critiqueResult;
  RecipeNutrition? nutritionResult;
  ScaledRecipe? scaled;
  PlanSuggestion? suggestion;
  WorkflowRun? workflow;
  String acceptedPlanId = 'new-plan';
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

  @override
  Future<RecipeCritique> critique(String recipeId) async {
    asked.add('critique:$recipeId');
    if (error != null) throw error!;
    return critiqueResult!;
  }

  @override
  Future<RecipeNutrition> nutrition(String recipeId) async {
    asked.add('nutrition:$recipeId');
    if (error != null) throw error!;
    return nutritionResult!;
  }

  @override
  Future<ScaledRecipe> scale(String recipeId, {required int from, required int to}) async {
    asked.add('scale:$recipeId:$from>$to');
    if (error != null) throw error!;
    return scaled!;
  }

  PlanOptions? lastOptions;

  @override
  Future<PlanSuggestion> suggestPlan(PlanRequest request, {required bool multiAgent, PlanOptions? options}) async {
    lastOptions = options;
    asked.add('plan:${multiAgent ? 'multi' : 'single'}:${request.householdId}:${request.startDate}:${request.days}:${request.mealTypes.join(',')}');
    if (error != null) throw error!;
    return suggestion!;
  }

  @override
  Future<WorkflowRun> runWorkflow(PlanRequest request) async {
    asked.add('workflow:${request.days}');
    if (error != null) throw error!;
    return workflow!;
  }

  @override
  Future<PlanSuggestion> approveWorkflow({
    required String? sessionId,
    required PlanSuggestion draft,
    required int days,
    required List<int> mealTypes,
    String? notes,
  }) async {
    asked.add('approve:$sessionId:$notes');
    if (error != null) throw error!;
    return draft;
  }

  @override
  Future<String> acceptPlan({required String name, required String householdId, required PlanSuggestion suggestion}) async {
    asked.add('accept:$name:$householdId:${suggestion.meals.length}');
    if (error != null) throw error!;
    return acceptedPlanId;
  }
}

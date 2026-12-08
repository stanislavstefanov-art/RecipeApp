/// What the server read off a receipt photo. Every field may be missing: the user reviews and completes it.
class ExtractedReceipt {
  const ExtractedReceipt({this.amount, this.currency, this.date, this.merchantName});

  factory ExtractedReceipt.fromJson(Map<String, dynamic> json) => ExtractedReceipt(
        amount: (json['amount'] as num?)?.toDouble(),
        currency: json['currency'] as String?,
        date: json['date'] as String?,
        merchantName: json['merchantName'] as String?,
      );

  final double? amount;
  final String? currency;
  final String? date;
  final String? merchantName;
}

/// The written spending summary for one month.
class ExpenseInsight {
  const ExpenseInsight({required this.summary, required this.keyFindings, required this.recommendations, required this.needsReview});

  factory ExpenseInsight.fromJson(Map<String, dynamic> json) => ExpenseInsight(
        summary: json['summary'] as String? ?? '',
        keyFindings: [for (final v in (json['keyFindings'] as List?) ?? const []) '$v'],
        recommendations: [for (final v in (json['recommendations'] as List?) ?? const []) '$v'],
        needsReview: json['needsReview'] as bool? ?? false,
      );

  final String summary;
  final List<String> keyFindings;
  final List<String> recommendations;
  final bool needsReview;
}

class Substitute {
  const Substitute({required this.name, required this.reason, this.quantityAdjustment, this.isDirectReplacement = false});

  factory Substitute.fromJson(Map<String, dynamic> json) => Substitute(
        name: json['name'] as String? ?? '',
        reason: json['reason'] as String? ?? '',
        quantityAdjustment: json['quantityAdjustment'] as String?,
        isDirectReplacement: json['isDirectReplacement'] as bool? ?? false,
      );

  final String name;
  final String reason;
  final String? quantityAdjustment;
  final bool isDirectReplacement;
}

class SubstitutionSuggestion {
  const SubstitutionSuggestion({required this.substitutes, required this.needsReview});

  factory SubstitutionSuggestion.fromJson(Map<String, dynamic> json) => SubstitutionSuggestion(
        substitutes: [
          for (final v in (json['substitutes'] as List?) ?? const []) Substitute.fromJson(v as Map<String, dynamic>),
        ],
        needsReview: json['needsReview'] as bool? ?? false,
      );

  final List<Substitute> substitutes;
  final bool needsReview;
}

class ImportedIngredient {
  const ImportedIngredient({required this.name, this.quantity, this.unit, this.notes});

  factory ImportedIngredient.fromJson(Map<String, dynamic> json) => ImportedIngredient(
        name: json['name'] as String? ?? '',
        quantity: (json['quantity'] as num?)?.toDouble(),
        unit: json['unit'] as String?,
        notes: json['notes'] as String?,
      );

  final String name;
  final double? quantity;
  final String? unit;
  final String? notes;
}

/// A recipe the server read out of text or a web page. Only a draft: nothing exists until the user creates it.
class ImportedRecipe {
  const ImportedRecipe({this.title, this.servings, required this.ingredients, required this.steps, required this.needsReview});

  factory ImportedRecipe.fromJson(Map<String, dynamic> json) => ImportedRecipe(
        title: json['title'] as String?,
        servings: (json['servings'] as num?)?.toInt(),
        ingredients: [
          for (final v in (json['ingredients'] as List?) ?? const []) ImportedIngredient.fromJson(v as Map<String, dynamic>),
        ],
        steps: [for (final v in (json['steps'] as List?) ?? const []) '$v'],
        needsReview: json['needsReview'] as bool? ?? false,
      );

  final String? title;
  final int? servings;
  final List<ImportedIngredient> ingredients;
  final List<String> steps;
  final bool needsReview;
}

class CritiqueDimension {
  const CritiqueDimension({required this.dimension, required this.rating, required this.rationale, required this.suggestions});

  factory CritiqueDimension.fromJson(Map<String, dynamic> j) => CritiqueDimension(
        dimension: j['dimension'] as String? ?? '',
        rating: (j['rating'] as num?)?.toInt() ?? 0,
        rationale: j['rationale'] as String? ?? '',
        suggestions: [for (final v in (j['suggestions'] as List?) ?? const []) '$v'],
      );

  final String dimension;
  final int rating;
  final String rationale;
  final List<String> suggestions;
}

class RecipeCritique {
  const RecipeCritique({required this.summary, required this.dimensions, required this.needsReview});

  factory RecipeCritique.fromJson(Map<String, dynamic> j) => RecipeCritique(
        summary: j['summary'] as String? ?? '',
        dimensions: [
          for (final v in (j['dimensions'] as List?) ?? const []) CritiqueDimension.fromJson(v as Map<String, dynamic>),
        ],
        needsReview: j['needsReview'] as bool? ?? false,
      );

  final String summary;
  final List<CritiqueDimension> dimensions;
  final bool needsReview;
}

class RecipeNutrition {
  const RecipeNutrition({required this.calories, required this.proteinG, required this.carbG, required this.fatG, required this.fiberG});

  factory RecipeNutrition.fromJson(Map<String, dynamic> j) {
    final t = (j['totals'] as Map<String, dynamic>?) ?? const {};
    double d(String k) => (t[k] as num?)?.toDouble() ?? 0;
    return RecipeNutrition(calories: d('calories'), proteinG: d('proteinG'), carbG: d('carbG'), fatG: d('fatG'), fiberG: d('fiberG'));
  }

  final double calories;
  final double proteinG;
  final double carbG;
  final double fatG;
  final double fiberG;
}

class ScaledIngredient {
  const ScaledIngredient({required this.name, required this.quantity, required this.unit});

  final String name;
  final double quantity;
  final String unit;
}

class ScaledRecipe {
  const ScaledRecipe({required this.toServings, required this.ingredients});

  factory ScaledRecipe.fromJson(Map<String, dynamic> j) => ScaledRecipe(
        toServings: (j['toServings'] as num?)?.toInt() ?? 0,
        ingredients: [
          for (final v in (j['ingredients'] as List?) ?? const [])
            ScaledIngredient(
              name: (v as Map)['name'] as String? ?? '',
              quantity: (v['quantity'] as num?)?.toDouble() ?? 0,
              unit: v['unit'] as String? ?? '',
            ),
        ],
      );

  final int toServings;
  final List<ScaledIngredient> ingredients;
}

class SuggestedMeal {
  const SuggestedMeal({required this.recipeId, required this.date, required this.mealType, required this.people});

  final String recipeId;
  final String date;
  final int mealType;
  final int people;
}

/// A meal plan the server proposes. [raw] is kept exactly as received: it is what gets sent back to accept it.
class PlanSuggestion {
  const PlanSuggestion({required this.name, required this.meals, required this.needsReview, this.notes, required this.raw});

  factory PlanSuggestion.fromJson(Map<String, dynamic> j) => PlanSuggestion(
        name: j['name'] as String? ?? '',
        meals: [
          for (final v in (j['entries'] as List?) ?? const [])
            SuggestedMeal(
              recipeId: (v as Map)['baseRecipeId'] as String? ?? '',
              date: v['plannedDate'] as String? ?? '',
              mealType: (v['mealType'] as num?)?.toInt() ?? 0,
              people: ((v['assignments'] as List?) ?? const []).length,
            ),
        ],
        needsReview: j['needsReview'] as bool? ?? false,
        notes: j['notes'] as String?,
        raw: j,
      );

  final String name;
  final List<SuggestedMeal> meals;
  final bool needsReview;
  final String? notes;
  final Map<String, dynamic> raw;
}

class GateCheck {
  const GateCheck({required this.name, required this.passed, required this.message});

  final String name;
  final bool passed;
  final String message;
}

/// The reviewed ("workflow") route: the draft plus the checks it went through, waiting for the user's approval.
class WorkflowRun {
  const WorkflowRun({required this.sessionId, required this.draft, required this.gates, this.blockedReason, required this.status});

  factory WorkflowRun.fromJson(Map<String, dynamic> j) {
    final result = (j['workflowResult'] as Map<String, dynamic>?) ?? const {};
    final draft = result['draft'];
    return WorkflowRun(
      sessionId: j['sessionId'] as String?,
      draft: draft is Map<String, dynamic> ? PlanSuggestion.fromJson(draft) : null,
      gates: [
        for (final g in (result['gateResults'] as List?) ?? const [])
          GateCheck(
            name: (g as Map)['gateName'] as String? ?? '',
            passed: g['passed'] as bool? ?? false,
            message: g['message'] as String? ?? '',
          ),
      ],
      blockedReason: result['blockedReason'] as String?,
      status: result['status'] as String? ?? '',
    );
  }

  final String? sessionId;
  final PlanSuggestion? draft;
  final List<GateCheck> gates;
  final String? blockedReason;
  final String status;
}

enum PlanSuggestMode { single, multiAgent, reviewed }

/// What the quick suggestion can also be told (the other modes ignore these on the server): which recipes to draw
/// from, ingredients to use up, and who eats which kind of meal (a meal type missing from the map means everyone).
class PlanOptions {
  const PlanOptions({
    this.source = 'all',
    this.origin = 'all',
    this.priorityIngredients = const [],
    this.personsPerMealType = const {},
  });

  /// `all`, `manual` or `imported`.
  final String source;

  /// `all`, `home` or `borrowed`.
  final String origin;
  final List<String> priorityIngredients;
  final Map<int, List<String>> personsPerMealType;
}

typedef PlanRequest = ({String name, String householdId, String startDate, int days, List<int> mealTypes});

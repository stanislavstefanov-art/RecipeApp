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

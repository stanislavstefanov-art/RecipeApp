/// Wire shapes of `GET /api/meal-plans/sync`.
///
/// What one person eats at a planned meal. The variation is kept so that editing the portion does not drop it.
class MealPlanAssignment {
  const MealPlanAssignment({
    required this.personId,
    required this.personName,
    required this.assignedRecipeId,
    required this.assignedRecipeName,
    this.recipeVariationId,
    this.portionMultiplier = 1,
    this.notes,
  });

  factory MealPlanAssignment.fromJson(Map<String, dynamic> j) => MealPlanAssignment(
        personId: j['personId'] as String,
        personName: j['personName'] as String? ?? '',
        assignedRecipeId: j['assignedRecipeId'] as String? ?? '',
        assignedRecipeName: j['assignedRecipeName'] as String? ?? '',
        recipeVariationId: j['recipeVariationId'] as String?,
        portionMultiplier: (j['portionMultiplier'] as num?)?.toDouble() ?? 1,
        notes: j['notes'] as String?,
      );

  Map<String, Object?> toJson() => {
        'personId': personId,
        'personName': personName,
        'assignedRecipeId': assignedRecipeId,
        'assignedRecipeName': assignedRecipeName,
        'recipeVariationId': recipeVariationId,
        'portionMultiplier': portionMultiplier,
        'notes': notes,
      };

  final String personId;
  final String personName;
  final String assignedRecipeId;
  final String assignedRecipeName;
  final String? recipeVariationId;
  final double portionMultiplier;
  final String? notes;
}

class MealPlanEntryDto {
  const MealPlanEntryDto({
    required this.id,
    required this.recipeId,
    required this.recipeName,
    required this.plannedDate,
    required this.mealType,
    required this.scope,
    required this.people,
    this.personIds = const [],
    this.assignments = const [],
    this.saladRecipeName,
  });

  factory MealPlanEntryDto.fromJson(Map<String, dynamic> j) => MealPlanEntryDto(
        id: j['id'] as String,
        recipeId: j['recipeId'] as String,
        recipeName: j['recipeName'] as String? ?? '',
        saladRecipeName: j['saladRecipeName'] as String?,
        plannedDate: j['plannedDate'] as String,
        mealType: j['mealType'] as int,
        scope: j['scope'] as int? ?? 1,
        people: [
          for (final a in j['assignments'] as List? ?? const []) (a as Map<String, dynamic>)['personName'] as String? ?? '',
        ].where((n) => n.isNotEmpty).toList(),
        personIds: [
          for (final a in j['assignments'] as List? ?? const []) (a as Map<String, dynamic>)['personId'] as String,
        ],
        assignments: [
          for (final a in j['assignments'] as List? ?? const []) MealPlanAssignment.fromJson(a as Map<String, dynamic>),
        ],
      );

  final String id;
  final String recipeId;
  final String recipeName;
  final String? saladRecipeName;
  final String plannedDate;
  final int mealType;
  final int scope;
  final List<String> people;
  final List<String> personIds;
  final List<MealPlanAssignment> assignments;
}

class MealPlanDto {
  const MealPlanDto({
    required this.id,
    required this.name,
    required this.householdId,
    required this.updatedAt,
    required this.entries,
  });

  factory MealPlanDto.fromJson(Map<String, dynamic> j) => MealPlanDto(
        id: j['id'] as String,
        name: j['name'] as String,
        householdId: j['householdId'] as String?,
        updatedAt: DateTime.parse(j['updatedAt'] as String).toUtc(),
        entries: [for (final e in j['entries'] as List? ?? const []) MealPlanEntryDto.fromJson(e as Map<String, dynamic>)],
      );

  final String id;
  final String name;
  final String? householdId;
  final DateTime updatedAt;
  final List<MealPlanEntryDto> entries;
}

class MealPlanSyncPage {
  const MealPlanSyncPage({required this.serverTime, required this.items, required this.liveIds});

  factory MealPlanSyncPage.fromJson(Map<String, dynamic> j) => MealPlanSyncPage(
        serverTime: DateTime.parse(j['serverTime'] as String).toUtc(),
        items: [for (final i in j['items'] as List) MealPlanDto.fromJson(i as Map<String, dynamic>)],
        liveIds: [for (final id in j['liveIds'] as List) id as String],
      );

  final DateTime serverTime;
  final List<MealPlanDto> items;
  final List<String> liveIds;
}

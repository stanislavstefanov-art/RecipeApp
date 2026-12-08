/// Wire shapes of `GET /api/recipes/sync`. Mirrors the backend `RecipeDto`.
class RecipeDto {
  const RecipeDto({
    required this.id,
    required this.name,
    required this.averageStars,
    required this.ratingCount,
    required this.imageUrl,
    required this.difficultyLevel,
    required this.recipeType,
    required this.origin,
    required this.mealsPerCook,
    required this.appropriateForMealTypes,
    required this.seasonality,
    required this.ingredients,
    required this.steps,
    required this.ratings,
    required this.myRatingStars,
    required this.updatedAt,
    required this.version,
    this.householdId,
    this.isImported = false,
  });

  factory RecipeDto.fromJson(Map<String, dynamic> j) => RecipeDto(
        id: j['id'] as String,
        name: j['name'] as String,
        averageStars: (j['averageStars'] as num?)?.toDouble(),
        ratingCount: j['ratingCount'] as int? ?? 0,
        imageUrl: j['imageUrl'] as String?,
        difficultyLevel: j['difficultyLevel'] as int?,
        recipeType: j['recipeType'] as int? ?? 1,
        origin: j['origin'] as int? ?? 1,
        mealsPerCook: j['mealsPerCook'] as int? ?? 1,
        appropriateForMealTypes: [for (final m in j['appropriateForMealTypes'] as List? ?? const []) m as int],
        seasonality: j['seasonality'] as int? ?? 0,
        ingredients: [
          for (final i in j['ingredients'] as List? ?? const []) IngredientDto.fromJson(i as Map<String, dynamic>),
        ],
        steps: [for (final s in j['steps'] as List? ?? const []) StepDto.fromJson(s as Map<String, dynamic>)],
        ratings: [for (final r in j['ratings'] as List? ?? const []) RatingDto.fromJson(r as Map<String, dynamic>)],
        myRatingStars: (j['myRating'] as Map<String, dynamic>?)?['stars'] as int?,
        updatedAt: DateTime.parse(j['updatedAt'] as String).toUtc(),
        version: j['version'] as int? ?? 0,
        householdId: j['householdId'] as String?,
        isImported: j['isImported'] as bool? ?? false,
      );

  final String id;
  final String name;
  final double? averageStars;
  final int ratingCount;
  final String? imageUrl;
  final int? difficultyLevel;
  final int recipeType;
  final int origin;
  final int mealsPerCook;
  final List<int> appropriateForMealTypes;
  final int seasonality;
  final bool isImported;
  final List<IngredientDto> ingredients;
  final List<StepDto> steps;
  final List<RatingDto> ratings;
  final int? myRatingStars;
  final DateTime updatedAt;
  final int version;
  final String? householdId;
}

class IngredientDto {
  const IngredientDto({required this.id, required this.name, required this.quantity, required this.unit});

  factory IngredientDto.fromJson(Map<String, dynamic> j) => IngredientDto(
        id: j['id'] as String,
        name: j['name'] as String,
        quantity: (j['quantity'] as num).toDouble(),
        unit: j['unit'] as String? ?? '',
      );

  final String id;
  final String name;
  final double quantity;
  final String unit;
}

class StepDto {
  const StepDto({required this.id, required this.order, required this.instruction});

  factory StepDto.fromJson(Map<String, dynamic> j) =>
      StepDto(id: j['id'] as String, order: j['order'] as int, instruction: j['instruction'] as String);

  final String id;
  final int order;
  final String instruction;
}

class RatingDto {
  const RatingDto({
    required this.id,
    required this.userId,
    required this.stars,
    required this.comment,
    required this.createdAt,
  });

  factory RatingDto.fromJson(Map<String, dynamic> j) => RatingDto(
        id: j['id'] as String,
        userId: j['userId'] as String,
        stars: j['stars'] as int,
        comment: j['comment'] as String?,
        createdAt: DateTime.parse(j['createdAt'] as String).toUtc(),
      );

  final String id;
  final String userId;
  final int stars;
  final String? comment;
  final DateTime createdAt;
}

class RecipeSyncPage {
  const RecipeSyncPage({required this.serverTime, required this.items, required this.liveIds});

  factory RecipeSyncPage.fromJson(Map<String, dynamic> j) => RecipeSyncPage(
        serverTime: DateTime.parse(j['serverTime'] as String).toUtc(),
        items: [for (final i in j['items'] as List) RecipeDto.fromJson(i as Map<String, dynamic>)],
        liveIds: [for (final id in j['liveIds'] as List) id as String],
      );

  final DateTime serverTime;
  final List<RecipeDto> items;
  final List<String> liveIds;
}

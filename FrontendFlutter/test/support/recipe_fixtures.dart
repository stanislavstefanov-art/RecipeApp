import 'package:recipes_flutter/features/recipes/api/recipe_dto.dart';

RecipeDto recipeDto({
  String id = 'r1',
  String name = 'Soup',
  List<String> ingredients = const ['Salt'],
  List<String> steps = const ['Boil'],
  int version = 1,
  String? householdId = 'h1',
  int recipeType = 1,
  int origin = 1,
  bool isImported = false,
  double? averageStars = 4.5,
}) =>
    RecipeDto(
      id: id,
      name: name,
      averageStars: averageStars,
      ratingCount: 1,
      imageUrl: null,
      difficultyLevel: 1,
      recipeType: recipeType,
      origin: origin,
      mealsPerCook: 1,
      appropriateForMealTypes: const [3],
      seasonality: 0,
      ingredients: [
        for (var i = 0; i < ingredients.length; i++)
          IngredientDto(id: '$id-i$i', name: ingredients[i], quantity: 1, unit: 'pcs'),
      ],
      steps: [for (var i = 0; i < steps.length; i++) StepDto(id: '$id-s$i', order: i + 1, instruction: steps[i])],
      ratings: [
        RatingDto(id: '$id-r', userId: 'u1', stars: 5, comment: null, createdAt: DateTime.utc(2026, 12, 1)),
      ],
      myRatingStars: 5,
      updatedAt: DateTime.utc(2026, 12, 5),
      version: version,
      householdId: householdId,
      isImported: isImported,
    );

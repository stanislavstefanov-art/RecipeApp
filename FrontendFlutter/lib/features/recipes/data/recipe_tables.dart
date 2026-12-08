import 'package:drift/drift.dart';

@DataClassName('RecipeRow')
class Recipes extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  RealColumn get averageStars => real().nullable()();
  IntColumn get ratingCount => integer()();
  TextColumn get imageUrl => text().nullable()();
  IntColumn get difficultyLevel => integer().nullable()();
  IntColumn get recipeType => integer()();
  IntColumn get origin => integer()();
  IntColumn get mealsPerCook => integer()();

  /// Made by the import (URL or text) rather than typed in.
  BoolColumn get isImported => boolean().withDefault(const Constant(false))();

  /// Comma-separated MealType ints, e.g. "2,3".
  TextColumn get appropriateForMealTypes => text()();
  IntColumn get seasonality => integer()();
  IntColumn get myRatingStars => integer().nullable()();
  TextColumn get householdId => text().nullable()();
  DateTimeColumn get updatedAt => dateTime()();
  IntColumn get version => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('IngredientRow')
class RecipeIngredients extends Table {
  TextColumn get id => text()();
  TextColumn get recipeId => text()();
  TextColumn get name => text()();
  RealColumn get quantity => real()();
  TextColumn get unit => text()();
  IntColumn get position => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('StepRow')
class RecipeSteps extends Table {
  TextColumn get id => text()();
  TextColumn get recipeId => text()();
  IntColumn get stepOrder => integer()();
  TextColumn get instruction => text()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('RatingRow')
class RecipeRatings extends Table {
  TextColumn get id => text()();
  TextColumn get recipeId => text()();
  TextColumn get userId => text()();
  IntColumn get stars => integer()();
  TextColumn get comment => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

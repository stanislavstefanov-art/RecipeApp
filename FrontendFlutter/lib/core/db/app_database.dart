import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../../features/recipes/data/recipe_tables.dart';
import 'sync_state_table.dart';

part 'app_database.g.dart';

/// One database file per signed-in user (`recipes_<userId>`), so accounts never mix.
@DriftDatabase(tables: [Recipes, RecipeIngredients, RecipeSteps, RecipeRatings, SyncStates])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  factory AppDatabase.forUser(String userId) => AppDatabase(driftDatabase(name: 'recipes_$userId'));

  @override
  int get schemaVersion => 1;
}

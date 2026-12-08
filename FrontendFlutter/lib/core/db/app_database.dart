import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../../features/cooking_log/data/cooking_log_tables.dart';
import '../../features/expenses/data/expense_tables.dart';
import '../../features/meal_plans/data/meal_plan_tables.dart';
import '../../features/people/data/reference_tables.dart';
import '../../features/recipes/data/recipe_tables.dart';
import '../../features/shopping/data/shopping_tables.dart';
import '../sync/outbox/outbox_table.dart';
import 'sync_state_table.dart';

part 'app_database.g.dart';

/// One database file per signed-in user (`recipes_<userId>`), so accounts never mix.
@DriftDatabase(tables: [
  Recipes,
  RecipeIngredients,
  RecipeSteps,
  RecipeRatings,
  SyncStates,
  OutboxCommands,
  ShoppingLists,
  ShoppingItems,
  ShoppingOutboxCommands,
  CookingLogEntries,
  CookingLogOutboxCommands,
  MealPlans,
  MealPlanEntries,
  MealPlanOutboxCommands,
  RefHouseholds,
  RefPersons,
  RefHouseholdPersons,
  RefProducts,
  ExpenseEntries,
  ExpenseOutboxCommands,
])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  factory AppDatabase.forUser(String userId) => AppDatabase(driftDatabase(name: 'recipes_$userId'));

  @override
  int get schemaVersion => 10;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            // FL-2: the household a new recipe belongs to, and the offline edit queue.
            await m.addColumn(recipes, recipes.householdId);
            await m.createTable(outboxCommands);
          }
          if (from < 3) {
            // FL-3: shopping lists and their own offline queue.
            await m.createTable(shoppingLists);
            await m.createTable(shoppingItems);
            await m.createTable(shoppingOutboxCommands);
          }
          if (from < 4) {
            // FL-5: the cooking log and its offline queue.
            await m.createTable(cookingLogEntries);
            await m.createTable(cookingLogOutboxCommands);
          }
          if (from < 5) {
            // FL-6: meal plans and their offline queue.
            await m.createTable(mealPlans);
            await m.createTable(mealPlanEntries);
            await m.createTable(mealPlanOutboxCommands);
          }
          if (from < 6) {
            // FL-7: households, people and products, and who eats each planned meal.
            await m.createTable(refHouseholds);
            await m.createTable(refPersons);
            await m.createTable(refHouseholdPersons);
            await m.createTable(refProducts);
            // A database older than v5 got meal_plan_entries (already with this column) from the step above.
            if (from >= 5) await m.addColumn(mealPlanEntries, mealPlanEntries.personIds);
          }
          if (from < 7) {
            // FL-8: expenses and their offline queue.
            await m.createTable(expenseEntries);
            await m.createTable(expenseOutboxCommands);
          }
          if (from < 8) {
            // FL-6.3: what each person eats at a planned meal. A database older than v5 got the column with the table.
            if (from >= 5) {
              await m.addColumn(mealPlanEntries, mealPlanEntries.assignments);
              await _forceFullPull('mealPlans');
            }
          }
          if (from < 9) {
            // FL-14: who cooked an entry. A database older than v4 got the column with the table.
            if (from >= 4) {
              await m.addColumn(cookingLogEntries, cookingLogEntries.preparedBy);
              await _forceFullPull('cookingLog');
            }
          }
          if (from < 10) {
            // FL-16: recipes made by the import, for the list filter. Recipes have existed since v1.
            await m.addColumn(recipes, recipes.isImported);
            await _forceFullPull('recipes');
          }
        },
      );

  /// A new column is filled by the server, but a normal pull only brings what changed since the last one. Forgetting
  /// the resource's watermark makes the next sync pull everything, so existing rows get the new value too.
  Future<void> _forceFullPull(String kind) => (delete(syncStates)..where((s) => s.key.equals('watermark.$kind'))).go();
}

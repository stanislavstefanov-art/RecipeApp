import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipes_flutter/core/db/app_database.dart';
import 'package:sqlite3/sqlite3.dart';

/// A database created by FL-1 (schema v1) must upgrade to v2 keeping its recipes.
void main() {
  test('upgrading from schema v1 keeps recipes and adds householdId and the outbox', () async {
    final executor = NativeDatabase.memory(setup: (Database raw) {
      raw.execute('''
        CREATE TABLE recipes (
          id TEXT NOT NULL PRIMARY KEY,
          name TEXT NOT NULL,
          average_stars REAL NULL,
          rating_count INTEGER NOT NULL,
          image_url TEXT NULL,
          difficulty_level INTEGER NULL,
          recipe_type INTEGER NOT NULL,
          origin INTEGER NOT NULL,
          meals_per_cook INTEGER NOT NULL,
          appropriate_for_meal_types TEXT NOT NULL,
          seasonality INTEGER NOT NULL,
          my_rating_stars INTEGER NULL,
          updated_at INTEGER NOT NULL,
          version INTEGER NOT NULL
        );
      ''');
      raw.execute("INSERT INTO recipes VALUES ('r1','Soup',NULL,0,NULL,NULL,1,1,1,'',0,NULL,1700000000,3);");
      raw.execute('PRAGMA user_version = 1;');
    });
    final db = AppDatabase(executor);
    addTearDown(db.close);

    final recipe = await (db.select(db.recipes)..where((r) => r.id.equals('r1'))).getSingle();
    expect(recipe.name, 'Soup');
    expect(recipe.version, 3);
    expect(recipe.householdId, isNull);

    await db.into(db.outboxCommands).insert(OutboxCommandsCompanion.insert(
          type: 'rename',
          recipeId: 'r1',
          payload: '{}',
          idempotencyKey: 'k',
          createdAt: DateTime.utc(2026, 12, 6),
        ));
    expect(await db.select(db.outboxCommands).get(), hasLength(1));

    // FL-3 tables exist after the upgrade.
    await db.into(db.shoppingLists).insert(
        ShoppingListsCompanion.insert(id: 'l1', name: 'Weekend', updatedAt: DateTime.utc(2026, 12, 7)));
    await db.into(db.shoppingItems).insert(ShoppingItemsCompanion.insert(
          id: 'i1',
          listId: 'l1',
          productName: 'Milk',
          quantity: 2,
          unit: 'l',
        ));
    await db.into(db.shoppingOutboxCommands).insert(ShoppingOutboxCommandsCompanion.insert(
          type: 'createList',
          listId: 'l1',
          payload: '{}',
          idempotencyKey: 'k',
          createdAt: DateTime.utc(2026, 12, 7),
        ));
    expect(await db.select(db.shoppingLists).get(), hasLength(1));
    expect(await db.select(db.shoppingItems).get(), hasLength(1));
    expect(await db.select(db.shoppingOutboxCommands).get(), hasLength(1));

    // FL-5 and FL-6 tables exist after the upgrade too.
    await db.into(db.cookingLogEntries).insert(CookingLogEntriesCompanion.insert(
          id: 'e1',
          recipeId: 'r1',
          recipeName: 'Soup',
          cookedOn: '2026-12-07',
          servings: 2,
          createdAt: DateTime.utc(2026, 12, 7),
        ));
    await db.into(db.mealPlans).insert(MealPlansCompanion.insert(id: 'p1', name: 'Week', updatedAt: DateTime.utc(2026, 12, 7)));
    await db.into(db.mealPlanEntries).insert(MealPlanEntriesCompanion.insert(
          id: 'm1',
          planId: 'p1',
          recipeId: 'r1',
          recipeName: 'Soup',
          plannedDate: '2026-12-07',
          mealType: 3,
          scope: 1,
        ));
    await db.into(db.mealPlanOutboxCommands).insert(MealPlanOutboxCommandsCompanion.insert(
          type: 'removeEntry',
          planId: 'p1',
          payload: '{}',
          idempotencyKey: 'k',
          createdAt: DateTime.utc(2026, 12, 7),
        ));
    expect(await db.select(db.cookingLogEntries).get(), hasLength(1));
    expect(await db.select(db.mealPlanEntries).get(), hasLength(1));
    expect(await db.select(db.mealPlanOutboxCommands).get(), hasLength(1));
  });
}

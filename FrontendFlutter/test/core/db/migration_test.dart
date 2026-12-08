import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipes_flutter/core/db/app_database.dart';
import 'package:sqlite3/sqlite3.dart';

/// A database created by FL-1 (schema v1) must upgrade to v2 keeping its recipes.
/// The sync watermarks still stored (sorted).
Future<List<String>> marks(AppDatabase db) async =>
    [for (final r in await db.select(db.syncStates).get()) r.key]..sort();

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
      raw.execute('CREATE TABLE sync_states (key TEXT NOT NULL PRIMARY KEY, value TEXT NULL);');
      raw.execute("INSERT INTO sync_states VALUES ('watermark.referenceData','2026-12-01T00:00:00.000Z');");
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

    // FL-7: who eats a planned meal (a new column with a default) and the reference-data tables.
    expect((await db.select(db.mealPlanEntries).getSingle()).personIds, '');
    await db.into(db.refHouseholds).insert(RefHouseholdsCompanion.insert(id: 'h1', name: 'Home'));
    await db.into(db.refPersons).insert(RefPersonsCompanion.insert(id: 'pe1', name: 'Elena'));
    await db.into(db.refHouseholdPersons).insert(RefHouseholdPersonsCompanion.insert(householdId: 'h1', personId: 'pe1'));
    await db.into(db.refProducts).insert(RefProductsCompanion.insert(id: 'pr1', name: 'Milk'));
    expect(await db.select(db.refPersons).get(), hasLength(1));
    expect(await db.select(db.refHouseholdPersons).get(), hasLength(1));

    // FL-8: expenses and their offline queue.
    await db.into(db.expenseEntries).insert(ExpenseEntriesCompanion.insert(
          id: 'x1',
          amountCents: 1250,
          currency: 'EUR',
          expenseDate: '2026-12-07',
          category: 1,
          createdAt: DateTime.utc(2026, 12, 7),
        ));
    await db.into(db.expenseOutboxCommands).insert(ExpenseOutboxCommandsCompanion.insert(
          type: 'logExpense',
          expenseId: 'x1',
          payload: '{}',
          idempotencyKey: 'k',
          createdAt: DateTime.utc(2026, 12, 7),
        ));
    expect((await db.select(db.expenseEntries).getSingle()).description, '');
    expect(await db.select(db.expenseOutboxCommands).get(), hasLength(1));
  });

  test('upgrading from schema v5 (meal plans without person ids) adds the column and keeps the meals', () async {
    final executor = NativeDatabase.memory(setup: (Database raw) {
      raw.execute('''
        CREATE TABLE meal_plan_entries (
          id TEXT NOT NULL PRIMARY KEY,
          plan_id TEXT NOT NULL,
          recipe_id TEXT NOT NULL,
          recipe_name TEXT NOT NULL,
          salad_recipe_name TEXT NULL,
          planned_date TEXT NOT NULL,
          meal_type INTEGER NOT NULL,
          scope INTEGER NOT NULL,
          people TEXT NOT NULL DEFAULT ''
        );
      ''');
      raw.execute("INSERT INTO meal_plan_entries VALUES ('m1','p1','r1','Soup',NULL,'2026-12-07',3,1,'Elena');");
      raw.execute('''
        CREATE TABLE cooking_log_entries (
          id TEXT NOT NULL PRIMARY KEY,
          recipe_id TEXT NOT NULL,
          recipe_name TEXT NOT NULL,
          cooked_on TEXT NOT NULL,
          servings INTEGER NOT NULL,
          notes TEXT NULL,
          created_at INTEGER NOT NULL
        );
      ''');
      raw.execute('CREATE TABLE recipes (id TEXT NOT NULL PRIMARY KEY, name TEXT NOT NULL);');
      raw.execute('CREATE TABLE sync_states (key TEXT NOT NULL PRIMARY KEY, value TEXT NULL);');
      raw.execute("INSERT INTO sync_states VALUES ('watermark.referenceData','2026-12-01T00:00:00.000Z');");
      raw.execute('PRAGMA user_version = 5;');
    });
    final db = AppDatabase(executor);
    addTearDown(db.close);

    final meal = await db.select(db.mealPlanEntries).getSingle();

    expect(meal.recipeName, 'Soup');
    expect(meal.people, 'Elena');
    expect(meal.personIds, '');
  });

  test('upgrading from schema v7 (meals without assignments) adds the column with an empty list', () async {
    final executor = NativeDatabase.memory(setup: (Database raw) {
      raw.execute('''
        CREATE TABLE meal_plan_entries (
          id TEXT NOT NULL PRIMARY KEY,
          plan_id TEXT NOT NULL,
          recipe_id TEXT NOT NULL,
          recipe_name TEXT NOT NULL,
          salad_recipe_name TEXT NULL,
          planned_date TEXT NOT NULL,
          meal_type INTEGER NOT NULL,
          scope INTEGER NOT NULL,
          people TEXT NOT NULL DEFAULT '',
          person_ids TEXT NOT NULL DEFAULT ''
        );
      ''');
      raw.execute("INSERT INTO meal_plan_entries VALUES ('m1','p1','r1','Soup',NULL,'2026-12-07',3,1,'Elena','elena');");
      raw.execute('''
        CREATE TABLE cooking_log_entries (
          id TEXT NOT NULL PRIMARY KEY,
          recipe_id TEXT NOT NULL,
          recipe_name TEXT NOT NULL,
          cooked_on TEXT NOT NULL,
          servings INTEGER NOT NULL,
          notes TEXT NULL,
          created_at INTEGER NOT NULL
        );
      ''');
      raw.execute('CREATE TABLE recipes (id TEXT NOT NULL PRIMARY KEY, name TEXT NOT NULL);');
      raw.execute('CREATE TABLE sync_states (key TEXT NOT NULL PRIMARY KEY, value TEXT NULL);');
      raw.execute("INSERT INTO sync_states VALUES ('watermark.mealPlans','2026-12-01T00:00:00.000Z');");
      raw.execute("INSERT INTO sync_states VALUES ('watermark.referenceData','2026-12-01T00:00:00.000Z');");
      raw.execute('PRAGMA user_version = 7;');
    });
    final db = AppDatabase(executor);
    addTearDown(db.close);

    final meal = await db.select(db.mealPlanEntries).getSingle();

    expect(meal.personIds, 'elena');
    expect(meal.assignments, '[]');
    expect(await marks(db), ['watermark.referenceData'], reason: 'meal plans are pulled in full next time');
  });

  test('upgrading from schema v8 (cooking log without who cooked) adds the column with nobody recorded', () async {
    final executor = NativeDatabase.memory(setup: (Database raw) {
      raw.execute('''
        CREATE TABLE cooking_log_entries (
          id TEXT NOT NULL PRIMARY KEY,
          recipe_id TEXT NOT NULL,
          recipe_name TEXT NOT NULL,
          cooked_on TEXT NOT NULL,
          servings INTEGER NOT NULL,
          notes TEXT NULL,
          created_at INTEGER NOT NULL
        );
      ''');
      raw.execute("INSERT INTO cooking_log_entries VALUES ('c1','r1','Soup','2026-12-01',2,NULL,1764590400);");
      raw.execute('CREATE TABLE recipes (id TEXT NOT NULL PRIMARY KEY, name TEXT NOT NULL);');
      raw.execute('CREATE TABLE sync_states (key TEXT NOT NULL PRIMARY KEY, value TEXT NULL);');
      raw.execute("INSERT INTO sync_states VALUES ('watermark.cookingLog','2026-12-01T00:00:00.000Z');");
      raw.execute("INSERT INTO sync_states VALUES ('watermark.referenceData','2026-12-01T00:00:00.000Z');");
      raw.execute('PRAGMA user_version = 8;');
    });
    final db = AppDatabase(executor);
    addTearDown(db.close);

    final entry = await db.select(db.cookingLogEntries).getSingle();

    expect(entry.recipeName, 'Soup');
    expect(entry.preparedBy, '');
    expect(await marks(db), ['watermark.referenceData'], reason: 'the cooking log is pulled in full next time');
  });

  test('upgrading from schema v9 (recipes without the imported flag) adds the column as not imported', () async {
    final executor = NativeDatabase.memory(setup: (Database raw) {
      raw.execute('CREATE TABLE recipes (id TEXT NOT NULL PRIMARY KEY, name TEXT NOT NULL);');
      raw.execute("INSERT INTO recipes VALUES ('r1','Soup');");
      raw.execute('CREATE TABLE sync_states (key TEXT NOT NULL PRIMARY KEY, value TEXT NULL);');
      raw.execute("INSERT INTO sync_states VALUES ('watermark.recipes','2026-12-01T00:00:00.000Z');");
      raw.execute("INSERT INTO sync_states VALUES ('watermark.referenceData','2026-12-01T00:00:00.000Z');");
      raw.execute('PRAGMA user_version = 9;');
    });
    final db = AppDatabase(executor);
    addTearDown(db.close);

    final rows = await db.customSelect('SELECT name, is_imported FROM recipes').get();

    expect(rows.single.read<String>('name'), 'Soup');
    expect(rows.single.read<int>('is_imported'), 0);
    expect(await marks(db), ['watermark.referenceData'], reason: 'recipes are pulled in full next time');
  });
}

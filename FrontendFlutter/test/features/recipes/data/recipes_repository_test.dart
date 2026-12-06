import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipes_flutter/core/db/app_database.dart';
import 'package:recipes_flutter/features/recipes/data/recipes_repository.dart';

import '../../../support/recipe_fixtures.dart';

void main() {
  late AppDatabase db;
  late RecipesRepository repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = RecipesRepository(db);
  });
  tearDown(() => db.close());

  test('applyPull inserts recipes with children, sorted by name', () async {
    await repo.applyPull(upserts: [recipeDto(id: 'b', name: 'Борш'), recipeDto(id: 'a', name: 'apple pie')], removeIds: {});

    final list = await repo.watchAll().first;
    expect(list.map((i) => i.recipe.name), ['apple pie', 'Борш']);
    expect(list.first.ingredientNames, ['Salt']);
  });

  test('applyPull replaces children of an existing recipe', () async {
    await repo.applyPull(upserts: [recipeDto(ingredients: ['Salt', 'Pepper'])], removeIds: {});
    await repo.applyPull(upserts: [recipeDto(ingredients: ['Sugar'], version: 2)], removeIds: {});

    final detail = await repo.watchDetail('r1').first;
    expect(detail!.ingredients.map((i) => i.name), ['Sugar']);
    expect(detail.recipe.version, 2);
  });

  test('applyPull removes recipes and their children', () async {
    await repo.applyPull(upserts: [recipeDto(id: 'r1'), recipeDto(id: 'r2')], removeIds: {});
    await repo.applyPull(upserts: [], removeIds: {'r1'});

    expect(await repo.allIds(), {'r2'});
    expect(await repo.watchDetail('r1').first, isNull);
    expect(await db.select(db.recipeIngredients).get(), hasLength(1));
  });

  test('watchDetail orders steps by order', () async {
    await repo.applyPull(upserts: [recipeDto(steps: ['First', 'Second'])], removeIds: {});

    final detail = await repo.watchDetail('r1').first;
    expect(detail!.steps.map((s) => s.instruction), ['First', 'Second']);
    expect(detail.ratings, hasLength(1));
  });
}

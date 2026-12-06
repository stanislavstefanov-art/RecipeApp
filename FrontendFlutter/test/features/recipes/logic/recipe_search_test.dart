import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipes_flutter/core/db/app_database.dart';
import 'package:recipes_flutter/features/recipes/data/recipes_repository.dart';
import 'package:recipes_flutter/features/recipes/logic/recipe_search.dart';

import '../../../support/recipe_fixtures.dart';

void main() {
  late List<RecipeListItem> items;

  setUpAll(() async {
    final db = AppDatabase(NativeDatabase.memory());
    final repo = RecipesRepository(db);
    await repo.applyPull(upserts: [
      recipeDto(id: '1', name: 'Пилешка супа', ingredients: ['Пиле', 'Моркови']),
      recipeDto(id: '2', name: 'Tomato salad', ingredients: ['Tomato', 'Feta']),
    ], removeIds: {});
    items = await repo.watchAll().first;
    await db.close();
  });

  test('empty query returns everything', () => expect(filterRecipes(items, '  '), hasLength(2)));

  test('matches name case-insensitively, including Cyrillic', () {
    expect(filterRecipes(items, 'ПИЛЕШКА').map((i) => i.recipe.id), ['1']);
  });

  test('matches ingredient names', () {
    expect(filterRecipes(items, 'feta').map((i) => i.recipe.id), ['2']);
    expect(filterRecipes(items, 'морк').map((i) => i.recipe.id), ['1']);
  });
}

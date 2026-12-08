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
      recipeDto(id: 'soup', name: 'Soup', recipeType: 1, origin: 1, averageStars: 4.5),
      recipeDto(id: 'salad', name: 'Salad', recipeType: 2, origin: 2, isImported: true, averageStars: 3),
      recipeDto(id: 'dip', name: 'Dip', recipeType: 3, origin: 3, isImported: true, averageStars: null),
      recipeDto(id: 'stew', name: 'Stew', recipeType: 1, origin: 1, averageStars: 2),
    ], removeIds: {});
    items = await repo.watchAll().first;
    await db.close();
  });

  List<String> ids(RecipeFilter f, [String q = '']) => (filterRecipes(items, q, filter: f).map((i) => i.recipe.id).toList()..sort());

  test('no filter keeps everything and counts nothing active', () {
    expect(ids(const RecipeFilter()), ['dip', 'salad', 'soup', 'stew']);
    expect(const RecipeFilter().isActive, isFalse);
  });

  test('by type', () => expect(ids(const RecipeFilter(type: 1)), ['soup', 'stew']));

  test('by source: made by hand or imported', () {
    expect(ids(const RecipeFilter(source: RecipeSource.manual)), ['soup', 'stew']);
    expect(ids(const RecipeFilter(source: RecipeSource.imported)), ['dip', 'salad']);
  });

  test('by kind (home, borrowed, bought)', () {
    expect(ids(const RecipeFilter(origin: 2)), ['salad']);
    expect(ids(const RecipeFilter(origin: 3)), ['dip']);
  });

  test('by minimum rating leaves out unrated recipes', () {
    expect(ids(const RecipeFilter(minStars: 3)), ['salad', 'soup']);
    expect(ids(const RecipeFilter(minStars: 5)), isEmpty);
  });

  test('filters combine with each other and with the search text', () {
    expect(ids(const RecipeFilter(type: 1, minStars: 3)), ['soup']);
    expect(ids(const RecipeFilter(source: RecipeSource.imported), 'sala'), ['salad']);
    expect(const RecipeFilter(type: 1, minStars: 3, origin: 1).activeCount, 3);
  });

  test('the imported flag survives the database', () {
    expect({for (final i in items) i.recipe.id: i.recipe.isImported}, {'soup': false, 'salad': true, 'dip': true, 'stew': false});
  });
}

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:recipes_flutter/core/db/app_database.dart';
import 'package:recipes_flutter/features/recipes/api/recipe_dto.dart';
import 'package:recipes_flutter/features/recipes/api/recipes_sync_api.dart';
import 'package:recipes_flutter/features/recipes/data/recipes_repository.dart';
import 'package:recipes_flutter/features/recipes/data/recipes_sync_resource.dart';

import '../../../support/recipe_fixtures.dart';

class _MockApi extends Mock implements RecipesSyncApi {}

void main() {
  test('fetches through the API and commits into the repository', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = RecipesRepository(db);
    await repo.applyPull(upserts: [recipeDto(id: 'old')], removeIds: {});
    final api = _MockApi();
    final page = RecipeSyncPage(serverTime: DateTime.utc(2026), items: [recipeDto(id: 'new')], liveIds: const ['new']);
    when(() => api.fetch(changedSince: null)).thenAnswer((_) async => page);
    final resource = RecipesSyncResource(api, repo);

    final batch = await resource.fetchChanges(null);
    await resource.commit(batches: [batch], removeIds: {'old'});

    expect(batch.itemIds, ['new']);
    expect(await repo.allIds(), {'new'});
  });
}

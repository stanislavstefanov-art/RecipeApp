import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:recipes_flutter/core/db/app_database.dart';
import 'package:recipes_flutter/core/sync/outbox/outbox_command.dart';
import 'package:recipes_flutter/core/sync/outbox/outbox_repository.dart';
import 'package:recipes_flutter/core/sync/sync_ports.dart';
import 'package:recipes_flutter/features/recipes/api/recipe_dto.dart';
import 'package:recipes_flutter/features/recipes/api/recipes_sync_api.dart';
import 'package:recipes_flutter/features/recipes/data/recipes_repository.dart';
import 'package:recipes_flutter/features/recipes/data/recipes_sync_resource.dart';

import '../../../support/recipe_fixtures.dart';

class _MockApi extends Mock implements RecipesSyncApi {}

void main() {
  late AppDatabase db;
  late RecipesRepository repo;
  late OutboxRepository outbox;
  late _MockApi api;
  late RecipesSyncResource resource;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = RecipesRepository(db);
    outbox = OutboxRepository(db);
    api = _MockApi();
    resource = RecipesSyncResource(api, repo, outbox);
  });
  tearDown(() => db.close());

  PullBatch batchOf(List<RecipeDto> items) =>
      PullBatch(serverTime: DateTime.utc(2026), itemIds: [for (final r in items) r.id], liveIds: const [], payload: items);

  test('fetches through the API and commits into the repository', () async {
    await repo.applyPull(upserts: [recipeDto(id: 'old')], removeIds: {});
    final page = RecipeSyncPage(serverTime: DateTime.utc(2026), items: [recipeDto(id: 'new')], liveIds: const ['new']);
    when(() => api.fetch(changedSince: null)).thenAnswer((_) async => page);

    final batch = await resource.fetchChanges(null);
    await resource.commit(batches: [batch], removeIds: {'old'});

    expect(batch.itemIds, ['new']);
    expect(await repo.allIds(), {'new'});
  });

  test('localIds hides recipes created offline that the server has not seen yet', () async {
    await repo.applyPull(upserts: [recipeDto(id: 'server'), recipeDto(id: 'offline')], removeIds: {});
    await outbox.enqueue(type: OutboxType.createRecipe, recipeId: 'offline', payload: {});

    expect(await resource.localIds(), {'server'});
  });

  test('commit does not overwrite a recipe that has queued edits', () async {
    await repo.applyPull(upserts: [recipeDto(id: 'r1', name: 'My offline name')], removeIds: {});
    await outbox.enqueue(type: OutboxType.rename, recipeId: 'r1', payload: {'name': 'My offline name'});

    await resource.commit(batches: [batchOf([recipeDto(id: 'r1', name: 'Server name'), recipeDto(id: 'r2')])], removeIds: {});

    final list = await repo.watchAll().first;
    expect(list.firstWhere((i) => i.recipe.id == 'r1').recipe.name, 'My offline name');
    expect(list.map((i) => i.recipe.id), containsAll(['r1', 'r2']));
  });

  test('a recipe deleted on the server is removed and its queued edits are rejected, not lost silently', () async {
    await repo.applyPull(upserts: [recipeDto(id: 'r1')], removeIds: {});
    await outbox.enqueue(type: OutboxType.rename, recipeId: 'r1', payload: {'name': 'X'});

    await resource.commit(batches: [batchOf([])], removeIds: {'r1'});

    expect(await repo.allIds(), isEmpty);
    final commands = await outbox.all();
    expect(commands.single.status, OutboxStatus.rejected);
    expect(commands.single.errorCode, 'Recipe.NotFound');
  });
}

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipes_flutter/core/db/app_database.dart';
import 'package:recipes_flutter/core/sync/outbox/outbox_command.dart';
import 'package:recipes_flutter/core/sync/outbox/outbox_repository.dart';

void main() {
  late AppDatabase db;
  late OutboxRepository outbox;
  var now = DateTime.utc(2026, 12, 6, 12);

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    now = DateTime.utc(2026, 12, 6, 12);
    outbox = OutboxRepository(db, clock: () => now);
  });
  tearDown(() => db.close());

  Future<int> add(OutboxType type, String recipe, {String? target, Map<String, dynamic> payload = const {}}) =>
      outbox.enqueue(type: type, recipeId: recipe, targetId: target, payload: payload);

  test('enqueue stores a pending command with its own idempotency key', () async {
    await add(OutboxType.rename, 'r1', payload: {'name': 'A'});
    await add(OutboxType.rename, 'r1', payload: {'name': 'B'});

    final all = await outbox.all();
    expect(all.map((c) => c.status), [OutboxStatus.pending, OutboxStatus.pending]);
    expect(all[0].payload['name'], 'A');
    expect(all[0].idempotencyKey, isNot(all[1].idempotencyKey));
    expect(all[0].createdAt, now);
  });

  test('pending() is ordered by id and excludes parked commands', () async {
    final a = await add(OutboxType.rename, 'r1');
    final b = await add(OutboxType.setType, 'r1');
    await add(OutboxType.rename, 'r2');
    await outbox.park(b, OutboxStatus.conflict, errorCode: 'Recipe.Conflict', errorMessage: 'x');

    final pending = await outbox.pending();

    expect(pending.map((c) => c.recipeId), ['r1', 'r2']);
    expect(pending.first.id, a);
  });

  test('lastInChain finds the newest command for the same target regardless of status', () async {
    await add(OutboxType.updateIngredient, 'r1', target: 'i1', payload: {'quantity': 1});
    final second = await add(OutboxType.updateIngredient, 'r1', target: 'i1', payload: {'quantity': 2});
    await add(OutboxType.updateIngredient, 'r1', target: 'i2', payload: {'quantity': 9});
    await outbox.park(second, OutboxStatus.rejected, errorMessage: 'no');

    final last = await outbox.lastInChain('r1', OutboxType.updateIngredient, 'i1');

    expect(last!.payload['quantity'], 2);
    expect(await outbox.lastInChain('r1', OutboxType.rename, null), isNull);
  });

  test('markSent records the first send time only once', () async {
    final id = await add(OutboxType.rename, 'r1');

    await outbox.markSent(id);
    now = now.add(const Duration(days: 2));
    await outbox.markSent(id);

    expect((await outbox.all()).single.firstSentAt, DateTime.utc(2026, 12, 6, 12));
  });

  test('park stores status, error and the server snapshot; requeue clears them', () async {
    final id = await add(OutboxType.rename, 'r1', payload: {'name': 'Mine', 'expectedName': 'Old'});

    await outbox.park(id, OutboxStatus.conflict,
        errorCode: 'Recipe.Conflict', errorMessage: 'changed', snapshot: {'name': 'Theirs'});
    final parked = (await outbox.all()).single;
    expect(parked.status, OutboxStatus.conflict);
    expect(parked.serverSnapshot, {'name': 'Theirs'});

    await outbox.requeue(id, payload: {'name': 'Mine', 'expectedName': 'Theirs'});
    final again = (await outbox.all()).single;
    expect(again.status, OutboxStatus.pending);
    expect(again.errorCode, isNull);
    expect(again.serverSnapshot, isNull);
    expect(again.payload['expectedName'], 'Theirs');
  });

  test('deleteChain removes every command for that target and nothing else', () async {
    await add(OutboxType.rename, 'r1');
    await add(OutboxType.rename, 'r1');
    await add(OutboxType.setType, 'r1');
    await add(OutboxType.rename, 'r2');

    await outbox.deleteChain('r1', OutboxType.rename, null);

    expect((await outbox.all()).map((c) => '${c.recipeId}:${c.type.name}'), ['r1:setType', 'r2:rename']);
  });

  test('counts and per-recipe state', () async {
    await add(OutboxType.rename, 'r1');
    final b = await add(OutboxType.setType, 'r2');
    await outbox.park(b, OutboxStatus.conflict, errorMessage: 'c');
    final c = await add(OutboxType.setType, 'r3');
    await outbox.park(c, OutboxStatus.rejected, errorMessage: 'r');

    final counts = await outbox.watchCounts().first;
    final states = await outbox.watchRecipeStates().first;

    expect(counts.pending, 1);
    expect(counts.parked, 2);
    expect(states['r1'], RecipeOutboxState.waiting);
    expect(states['r2'], RecipeOutboxState.needsAttention);
    expect(states['r3'], RecipeOutboxState.needsAttention);
    expect(states['r4'], isNull);
  });

  test('oldestPendingCreatedAt ignores parked commands', () async {
    final first = await add(OutboxType.rename, 'r1');
    await outbox.park(first, OutboxStatus.conflict, errorMessage: 'c');
    now = now.add(const Duration(hours: 3));
    await add(OutboxType.rename, 'r2');

    expect(await outbox.oldestPendingCreatedAt(), DateTime.utc(2026, 12, 6, 15));
  });

  test('rejectAllForRecipe parks its pending commands but leaves other recipes alone', () async {
    await add(OutboxType.rename, 'r1');
    await add(OutboxType.setType, 'r1');
    await add(OutboxType.rename, 'r2');

    await outbox.rejectAllForRecipe('r1', errorCode: 'Recipe.NotFound', errorMessage: 'gone');

    final all = await outbox.all();
    expect(all.where((c) => c.recipeId == 'r1').map((c) => c.status), [OutboxStatus.rejected, OutboxStatus.rejected]);
    expect(all.singleWhere((c) => c.recipeId == 'r2').status, OutboxStatus.pending);
    expect(all.first.errorCode, 'Recipe.NotFound');
  });

  test('recipeIdsWithCommands lists every recipe that still has any command', () async {
    await add(OutboxType.rename, 'r1');
    final b = await add(OutboxType.rename, 'r2');
    await outbox.park(b, OutboxStatus.stale, errorMessage: 's');

    expect(await outbox.recipeIdsWithCommands(), {'r1', 'r2'});
  });
}

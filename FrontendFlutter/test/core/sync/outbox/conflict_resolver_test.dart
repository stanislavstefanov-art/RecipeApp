import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipes_flutter/core/api/api_exceptions.dart';
import 'package:recipes_flutter/core/db/app_database.dart';
import 'package:recipes_flutter/core/sync/outbox/conflict_resolver.dart';
import 'package:recipes_flutter/core/sync/outbox/http_outbox_sender.dart';
import 'package:recipes_flutter/core/sync/outbox/outbox_command.dart';
import 'package:recipes_flutter/core/sync/outbox/outbox_repository.dart';
import 'package:recipes_flutter/features/recipes/data/recipe_editor.dart';
import 'package:recipes_flutter/features/recipes/data/recipes_repository.dart';

import '../../../support/recipe_fixtures.dart';

class _FakeSender implements OutboxSender {
  Map<String, dynamic>? server;
  Object? fetchError;
  int fetches = 0;

  @override
  Future<void> send(OutboxCommand command) async {}

  @override
  Future<Map<String, dynamic>?> fetchRecipe(String recipeId) async {
    fetches++;
    if (fetchError != null) throw fetchError!;
    return server;
  }
}

Map<String, dynamic> serverRecipe({
  String name = 'Theirs',
  int recipeType = 1,
  List<Map<String, dynamic>> ingredients = const [],
  List<Map<String, dynamic>> steps = const [],
  int seasonality = 0,
}) =>
    {
      'id': 'r1',
      'name': name,
      'ingredients': ingredients,
      'steps': steps,
      'averageStars': null,
      'ratingCount': 0,
      'ratings': <Map<String, dynamic>>[],
      'myRating': null,
      'imageUrl': null,
      'difficultyLevel': null,
      'recipeType': recipeType,
      'origin': 1,
      'mealsPerCook': 1,
      'appropriateForMealTypes': <int>[],
      'seasonality': seasonality,
      'updatedAt': '2026-12-06T10:00:00+00:00',
      'version': 9,
      'householdId': 'h1',
    };

void main() {
  late AppDatabase db;
  late RecipesRepository repo;
  late OutboxRepository outbox;
  late RecipeEditor editor;
  late _FakeSender sender;
  late ConflictResolver resolver;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    repo = RecipesRepository(db);
    outbox = OutboxRepository(db);
    editor = RecipeEditor(db, outbox, userId: 'me');
    sender = _FakeSender();
    resolver = ConflictResolver(repository: repo, outbox: outbox, sender: sender);
    await repo.applyPull(upserts: [
      recipeDto(id: 'r1', name: 'Soup', ingredients: ['Salt'], steps: ['Chop']),
    ], removeIds: {});
  });
  tearDown(() => db.close());

  Future<RecipeDetail> detail() async => (await repo.watchDetail('r1').first)!;

  Future<OutboxCommand> parkLast({Map<String, dynamic>? snapshot, OutboxStatus status = OutboxStatus.conflict}) async {
    final last = (await outbox.all()).last;
    await outbox.park(last.id, status, errorCode: 'Recipe.Conflict', errorMessage: 'changed', snapshot: snapshot);
    return (await outbox.all()).firstWhere((c) => c.id == last.id);
  }

  group('keepMine', () {
    test('re-queues the edit with the server value as the new "value I saw"', () async {
      await editor.rename('r1', 'Mine');
      final c = await parkLast(snapshot: serverRecipe(name: 'Theirs'));

      await resolver.keepMine(c);

      final again = (await outbox.all()).single;
      expect(again.status, OutboxStatus.pending);
      expect(again.payload, {'name': 'Mine', 'expectedName': 'Theirs'});
      expect((await detail()).recipe.name, 'Mine');
    });

    test('an ingredient edit takes the server ingredient values', () async {
      await editor.updateIngredient('r1', 'r1-i0', name: 'Sea salt', quantity: 3, unit: 'tsp');
      final c = await parkLast(snapshot: serverRecipe(ingredients: [
        {'id': 'r1-i0', 'name': 'Salt', 'quantity': 2.0, 'unit': 'g'},
      ]));

      await resolver.keepMine(c);

      final again = (await outbox.all()).single;
      expect(again.payload['expectedName'], 'Salt');
      expect(again.payload['expectedQuantity'], 2.0);
      expect(again.payload['expectedUnit'], 'g');
      expect(again.payload['quantity'], 3.0);
    });

    test('fetches the server recipe when no snapshot was captured', () async {
      await editor.setType('r1', 2);
      final c = await parkLast();
      sender.server = serverRecipe(recipeType: 3);

      await resolver.keepMine(c);

      expect(sender.fetches, 1);
      expect((await outbox.all()).single.payload, {'value': 2, 'expected': 3});
    });

    test('needs a connection when the snapshot is missing and the server cannot be reached', () async {
      await editor.setType('r1', 2);
      final c = await parkLast();
      sender.fetchError = const NetworkException();

      await expectLater(resolver.keepMine(c), throwsA(isA<NetworkException>()));

      expect((await outbox.all()).single.status, OutboxStatus.conflict);
    });

    test('if the ingredient was deleted on the server the edit is rejected instead of re-queued', () async {
      await editor.updateIngredient('r1', 'r1-i0', name: 'Sea salt', quantity: 3, unit: 'tsp');
      final c = await parkLast(snapshot: serverRecipe(ingredients: []));

      await resolver.keepMine(c);

      final parked = (await outbox.all()).single;
      expect(parked.status, OutboxStatus.rejected);
      expect(parked.errorCode, 'Ingredient.NotFound');
    });
  });

  group('keepServer', () {
    test('drops my edits to that field and restores the server value, leaving other queued edits alone', () async {
      await editor.rename('r1', 'Mine');
      await editor.rename('r1', 'Mine again');
      await editor.setSeasonality('r1', 2);
      final conflict = (await outbox.all()).first;
      await outbox.park(conflict.id, OutboxStatus.conflict,
          errorCode: 'Recipe.Conflict', errorMessage: 'x', snapshot: serverRecipe(name: 'Theirs'));

      await resolver.keepServer((await outbox.all()).first);

      expect((await outbox.all()).map((c) => c.type), [OutboxType.setSeasonality]);
      final d = await detail();
      expect(d.recipe.name, 'Theirs');
      expect(d.recipe.seasonality, 2, reason: 'my other queued edit stays');
    });

    test('when nothing else is queued the whole recipe is replaced by the server version', () async {
      await editor.rename('r1', 'Mine');
      final c = await parkLast(snapshot: serverRecipe(name: 'Theirs', recipeType: 3, steps: [
        {'id': 's9', 'order': 1, 'instruction': 'Server step'},
      ]));

      await resolver.keepServer(c);

      expect(await outbox.all(), isEmpty);
      final d = await detail();
      expect(d.recipe.name, 'Theirs');
      expect(d.recipe.recipeType, 3);
      expect(d.steps.map((s) => s.instruction), ['Server step']);
      expect(d.recipe.version, 9);
    });

    test('an ingredient edit is restored from the server ingredient', () async {
      await editor.updateIngredient('r1', 'r1-i0', name: 'Sea salt', quantity: 3, unit: 'tsp');
      await editor.setSeasonality('r1', 2);
      final first = (await outbox.all()).first;
      await outbox.park(first.id, OutboxStatus.conflict, errorMessage: 'x', snapshot: serverRecipe(ingredients: [
        {'id': 'r1-i0', 'name': 'Salt', 'quantity': 2.0, 'unit': 'g'},
      ]));

      await resolver.keepServer((await outbox.all()).first);

      final i = (await detail()).ingredients.single;
      expect([i.name, i.quantity, i.unit], ['Salt', 2.0, 'g']);
    });

    test('a recipe deleted on the server disappears together with its queued edits', () async {
      await editor.rename('r1', 'Mine');
      final c = await parkLast();
      sender.fetchError = const ApiProblemException(statusCode: 404, code: 'Recipe.NotFound');

      await resolver.keepServer(c);

      expect(await outbox.all(), isEmpty);
      expect(await repo.allIds(), isEmpty);
    });
  });

  group('discard', () {
    test('drops a rejected add together with later edits to the same item and removes the local item', () async {
      final id = await editor.addIngredient('r1', name: 'Pepper', quantity: 1, unit: 'g');
      await editor.updateIngredient('r1', id, name: 'Pepper', quantity: 2, unit: 'g');
      await editor.setSeasonality('r1', 2);
      final add = (await outbox.all()).first;
      await outbox.park(add.id, OutboxStatus.rejected, errorMessage: 'bad');
      sender.server = serverRecipe();

      await resolver.discard((await outbox.all()).first);

      expect((await outbox.all()).map((c) => c.type), [OutboxType.setSeasonality]);
      expect((await detail()).ingredients.map((i) => i.name), ['Salt']);
    });

    test('discarding a rejected create removes the recipe that never reached the server', () async {
      final id = await editor.createRecipe(name: 'Offline', householdId: 'h1');
      await editor.rename(id, 'Offline 2');
      final create = (await outbox.all()).first;
      await outbox.park(create.id, OutboxStatus.rejected, errorMessage: 'bad');
      sender.fetchError = const ApiProblemException(statusCode: 404, code: 'Recipe.NotFound');

      await resolver.discard((await outbox.all()).first);

      expect(await outbox.all(), isEmpty);
      expect(await repo.allIds(), {'r1'});
    });

    test('needs a connection: nothing changes when the server cannot be reached', () async {
      await editor.rename('r1', 'Mine');
      final c = await parkLast(status: OutboxStatus.stale);
      sender.fetchError = const NetworkException();

      await expectLater(resolver.discard(c), throwsA(isA<NetworkException>()));

      expect(await outbox.all(), hasLength(1));
      expect((await detail()).recipe.name, 'Mine');
    });
  });
}

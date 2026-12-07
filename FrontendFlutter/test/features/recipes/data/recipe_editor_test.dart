import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipes_flutter/core/db/app_database.dart';
import 'package:recipes_flutter/core/sync/outbox/outbox_command.dart';
import 'package:recipes_flutter/core/sync/outbox/outbox_repository.dart';
import 'package:recipes_flutter/features/recipes/data/recipe_editor.dart';
import 'package:recipes_flutter/features/recipes/data/recipes_repository.dart';

import '../../../support/recipe_fixtures.dart';

void main() {
  late AppDatabase db;
  late RecipesRepository repo;
  late OutboxRepository outbox;
  late RecipeEditor editor;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    repo = RecipesRepository(db);
    outbox = OutboxRepository(db);
    editor = RecipeEditor(db, outbox, userId: 'me');
    await repo.applyPull(upserts: [
      recipeDto(id: 'r1', name: 'Soup', ingredients: ['Salt'], steps: ['Chop', 'Boil', 'Serve']),
    ], removeIds: {});
  });
  tearDown(() => db.close());

  Future<RecipeDetail> detail([String id = 'r1']) async => (await repo.watchDetail(id).first)!;
  Future<List<OutboxCommand>> commands() => outbox.all();

  group('createRecipe', () {
    test('inserts a local recipe and queues a create with the same client id', () async {
      final id = await editor.createRecipe(name: 'New', householdId: 'h1', recipeType: 2, origin: 3, difficultyLevel: 2);

      final created = (await detail(id)).recipe;
      expect(created.name, 'New');
      expect(created.householdId, 'h1');
      expect(created.recipeType, 2);
      expect(created.origin, 3);
      expect(created.difficultyLevel, 2);
      final command = (await commands()).single;
      expect(command.type, OutboxType.createRecipe);
      expect(command.recipeId, id);
      expect(command.payload, {'id': id, 'name': 'New', 'householdId': 'h1', 'recipeType': 2, 'origin': 3, 'difficultyLevel': 2});
    });

    test('defaultHouseholdId is the most common household of local recipes, null when there are none', () async {
      await repo.applyPull(upserts: [
        recipeDto(id: 'a', householdId: 'h2'),
        recipeDto(id: 'b', householdId: 'h2'),
      ], removeIds: {});
      expect(await editor.defaultHouseholdId(), 'h2');

      final empty = RecipeEditor(AppDatabase(NativeDatabase.memory()), outbox, userId: 'me');
      expect(await empty.defaultHouseholdId(), isNull);
    });
  });

  group('overwriting edits', () {
    test('rename applies locally and queues the name the user saw as expected', () async {
      await editor.rename('r1', 'Better soup');

      expect((await detail()).recipe.name, 'Better soup');
      final c = (await commands()).single;
      expect(c.type, OutboxType.rename);
      expect(c.payload, {'name': 'Better soup', 'expectedName': 'Soup'});
    });

    test('a second rename chains: its expected is the previous queued value, not the server one', () async {
      await editor.rename('r1', 'B');
      await editor.rename('r1', 'C');

      final all = await commands();
      expect(all[0].payload, {'name': 'B', 'expectedName': 'Soup'});
      expect(all[1].payload, {'name': 'C', 'expectedName': 'B'});
    });

    test('renaming to the same name queues nothing', () async {
      await editor.rename('r1', 'Soup');

      expect(await commands(), isEmpty);
    });

    test('scalar setters apply locally and queue value + expected', () async {
      await editor.setType('r1', 2);
      await editor.setOrigin('r1', 3);
      await editor.setMealsPerCook('r1', 2);
      await editor.setSeasonality('r1', 4);

      final r = (await detail()).recipe;
      expect([r.recipeType, r.origin, r.mealsPerCook, r.seasonality], [2, 3, 2, 4]);
      final byType = {for (final c in await commands()) c.type: c.payload};
      expect(byType[OutboxType.setType], {'value': 2, 'expected': 1});
      expect(byType[OutboxType.setOrigin], {'value': 3, 'expected': 1});
      expect(byType[OutboxType.setMealsPerCook], {'value': 2, 'expected': 1});
      expect(byType[OutboxType.setSeasonality], {'value': 4, 'expected': 0});
    });

    test('difficulty can be cleared and keeps a null expected when unset', () async {
      await editor.setDifficulty('r1', null);
      await editor.setDifficulty('r1', 3);

      final all = await commands();
      expect(all[0].payload, {'value': null, 'expected': 1});
      expect(all[1].payload, {'value': 3, 'expected': null});
      expect((await detail()).recipe.difficultyLevel, 3);
    });

    test('suitable meal types are stored sorted and expected is the previous set', () async {
      await editor.setSuitableMealTypes('r1', [3, 1]);

      expect((await detail()).recipe.appropriateForMealTypes, '1,3');
      expect((await commands()).single.payload, {
        'value': [1, 3],
        'expected': [3],
      });
    });
  });

  group('ingredients', () {
    test('addIngredient inserts at the end with a client id and queues it', () async {
      final id = await editor.addIngredient('r1', name: 'Pepper', quantity: 2, unit: 'g');

      final d = await detail();
      expect(d.ingredients.map((i) => i.name), ['Salt', 'Pepper']);
      expect(d.ingredients.last.id, id);
      final c = (await commands()).single;
      expect(c.type, OutboxType.addIngredient);
      expect(c.payload, {'id': id, 'name': 'Pepper', 'quantity': 2.0, 'unit': 'g'});
    });

    test('updateIngredient applies locally and queues the values it saw', () async {
      await editor.updateIngredient('r1', 'r1-i0', name: 'Sea salt', quantity: 3, unit: 'tsp');

      final i = (await detail()).ingredients.single;
      expect([i.name, i.quantity, i.unit], ['Sea salt', 3.0, 'tsp']);
      final c = (await commands()).single;
      expect(c.targetId, 'r1-i0');
      expect(c.payload, {
        'id': 'r1-i0',
        'name': 'Sea salt',
        'quantity': 3.0,
        'unit': 'tsp',
        'expectedName': 'Salt',
        'expectedQuantity': 1.0,
        'expectedUnit': 'pcs',
      });
    });

    test('updating an ingredient added offline expects the values it was added with', () async {
      final id = await editor.addIngredient('r1', name: 'Pepper', quantity: 2, unit: 'g');
      await editor.updateIngredient('r1', id, name: 'Pepper', quantity: 5, unit: 'g');

      final update = (await commands()).last;
      expect(update.payload['expectedQuantity'], 2.0);
    });
  });

  group('steps', () {
    test('addStep appends in order with a client id', () async {
      final id = await editor.addStep('r1', 'Eat');

      final steps = (await detail()).steps;
      expect(steps.map((s) => s.instruction), ['Chop', 'Boil', 'Serve', 'Eat']);
      expect(steps.last.id, id);
      expect(steps.last.stepOrder, 4);
      expect((await commands()).single.payload, {'id': id, 'instruction': 'Eat'});
    });

    test('updateStep applies locally and queues the instruction it saw', () async {
      await editor.updateStep('r1', 'r1-s1', 'Boil gently');

      expect((await detail()).steps.map((s) => s.instruction), ['Chop', 'Boil gently', 'Serve']);
      expect((await commands()).single.payload, {'id': 'r1-s1', 'instruction': 'Boil gently', 'expectedInstruction': 'Boil'});
    });

    test('moveStep up swaps with the previous step locally and queues a move', () async {
      await editor.moveStep('r1', 'r1-s2', 'up');

      expect((await detail()).steps.map((s) => s.instruction), ['Chop', 'Serve', 'Boil']);
      final c = (await commands()).single;
      expect(c.type, OutboxType.moveStep);
      expect(c.payload, {'id': 'r1-s2', 'direction': 'up'});
    });

    test('moving the first step up (or last down) is a no-op that queues nothing', () async {
      await editor.moveStep('r1', 'r1-s0', 'up');
      await editor.moveStep('r1', 'r1-s2', 'down');

      expect(await commands(), isEmpty);
      expect((await detail()).steps.map((s) => s.instruction), ['Chop', 'Boil', 'Serve']);
    });
  });

  group('rate', () {
    test('sets my rating, replaces my old rating row and recomputes the average', () async {
      await editor.rate('r1', stars: 3, comment: 'ok');

      final d = await detail();
      expect(d.recipe.myRatingStars, 3);
      expect(d.recipe.ratingCount, 2); // another user's rating plus mine
      expect(d.recipe.averageStars, 4.0);
      expect(d.ratings.where((r) => r.userId == 'me'), hasLength(1));
      expect((await commands()).single.payload, {'stars': 3, 'comment': 'ok'});
    });
  });

  group('deletes', () {
    test('deleteRecipe removes it and its children at once and queues one delete', () async {
      await editor.rename('r1', 'Better soup'); // an edit that is about to be pointless

      await editor.deleteRecipe('r1');

      expect(await repo.watchDetail('r1').first, isNull);
      expect(await repo.allIds(), isEmpty);
      final c = (await commands()).single;
      expect(c.type, OutboxType.deleteRecipe);
      expect(c.recipeId, 'r1');
      expect(c.payload['name'], 'Better soup');
    });

    test('a recipe created offline and never sent is simply forgotten', () async {
      final id = await editor.createRecipe(name: 'Draft', householdId: 'h1');
      await editor.addStep(id, 'Mix');

      await editor.deleteRecipe(id);

      expect(await repo.allIds(), {'r1'});
      expect(await commands(), isEmpty);
    });

    test('a created-but-already-sent recipe still gets a delete queued', () async {
      final id = await editor.createRecipe(name: 'Sent', householdId: 'h1');
      await outbox.markSent((await commands()).first.id);

      await editor.deleteRecipe(id);

      final c = await commands();
      expect(c.map((x) => x.type), [OutboxType.deleteRecipe]);
    });

    test('removeIngredient deletes the row, drops unsent edits of it and queues the removal', () async {
      await editor.updateIngredient('r1', 'r1-i0', name: 'Sea salt', quantity: 2, unit: 'tsp');

      await editor.removeIngredient('r1', 'r1-i0');

      expect((await detail()).ingredients, isEmpty);
      final c = (await commands()).single;
      expect(c.type, OutboxType.removeIngredient);
      expect(c.targetId, 'r1-i0');
      expect(c.payload['id'], 'r1-i0');
    });

    test('removeStep renumbers the rest like the server does and queues the removal', () async {
      await editor.removeStep('r1', 'r1-s1');

      final steps = (await detail()).steps;
      expect(steps.map((s) => s.instruction), ['Chop', 'Serve']);
      expect(steps.map((s) => s.stepOrder), [1, 2]);
      expect((await commands()).single.type, OutboxType.removeStep);
    });

    test('removing something that is not there queues nothing', () async {
      await editor.removeIngredient('r1', 'nope');
      await editor.removeStep('r1', 'nope');

      expect(await commands(), isEmpty);
    });

    test('deleteMyRating clears my rating, recomputes the average and drops an unsent rating', () async {
      await editor.rate('r1', stars: 3);

      await editor.deleteMyRating('r1');

      final d = await detail();
      expect(d.recipe.myRatingStars, isNull);
      expect(d.recipe.ratingCount, 1); // the other user's rating remains
      expect(d.ratings.where((r) => r.userId == 'me'), isEmpty);
      expect((await commands()).single.type, OutboxType.deleteRating);
    });
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:recipes_flutter/core/api/api_client.dart';
import 'package:recipes_flutter/core/sync/outbox/http_outbox_sender.dart';
import 'package:recipes_flutter/core/sync/outbox/outbox_command.dart';

class _MockClient extends Mock implements ApiClient {}

OutboxCommand cmd(OutboxType type, Map<String, dynamic> payload, {String recipe = 'r1', String? target, String key = 'key-1'}) =>
    OutboxCommand(
      id: 1,
      type: type,
      recipeId: recipe,
      targetId: target,
      payload: payload,
      idempotencyKey: key,
      status: OutboxStatus.pending,
      errorCode: null,
      errorMessage: null,
      serverSnapshot: null,
      createdAt: DateTime.utc(2026),
      firstSentAt: null,
    );

void main() {
  late _MockClient client;
  late HttpOutboxSender sender;

  setUp(() {
    client = _MockClient();
    sender = HttpOutboxSender(client);
    when(() => client.postJson(any(), any(), headers: any(named: 'headers'))).thenAnswer((_) async => null);
    when(() => client.putJson(any(), any(), headers: any(named: 'headers'))).thenAnswer((_) async => null);
  });

  void verifyPost(String path, Map<String, dynamic> body) =>
      verify(() => client.postJson(path, body, headers: {'Idempotency-Key': 'key-1'})).called(1);

  void verifyPut(String path, Map<String, dynamic> body) =>
      verify(() => client.putJson(path, body, headers: any(named: 'headers'))).called(1);

  test('createRecipe posts the client id, household and attributes', () async {
    await sender.send(cmd(OutboxType.createRecipe, {
      'id': 'r1',
      'name': 'Soup',
      'householdId': 'h1',
      'recipeType': 2,
      'origin': 3,
      'difficultyLevel': 1,
    }));

    verifyPost('/api/recipes', {
      'id': 'r1',
      'name': 'Soup',
      'householdId': 'h1',
      'recipeType': 2,
      'origin': 3,
      'difficultyLevel': 1,
    });
  });

  test('rename puts the new and expected name', () async {
    await sender.send(cmd(OutboxType.rename, {'name': 'B', 'expectedName': 'A'}));

    verifyPut('/api/recipes/r1', {'name': 'B', 'expectedName': 'A'});
  });

  test('scalar setters put value and expectedValue to their own endpoints', () async {
    await sender.send(cmd(OutboxType.setType, {'value': 2, 'expected': 1}));
    await sender.send(cmd(OutboxType.setOrigin, {'value': 3, 'expected': 1}));
    await sender.send(cmd(OutboxType.setMealsPerCook, {'value': 2, 'expected': 1}));
    await sender.send(cmd(OutboxType.setSeasonality, {'value': 4, 'expected': 0}));

    verifyPut('/api/recipes/r1/type', {'recipeType': 2, 'expectedValue': 1});
    verifyPut('/api/recipes/r1/origin', {'origin': 3, 'expectedValue': 1});
    verifyPut('/api/recipes/r1/meals-per-cook', {'mealsPerCook': 2, 'expectedValue': 1});
    verifyPut('/api/recipes/r1/seasonality', {'seasonality': 4, 'expectedValue': 0});
  });

  test('difficulty always says it carries an expected value, even when that is null', () async {
    await sender.send(cmd(OutboxType.setDifficulty, {'value': null, 'expected': 2}));

    verifyPut('/api/recipes/r1/difficulty',
        {'difficultyLevel': null, 'expectedDifficultyLevel': 2, 'hasExpectedDifficulty': true});
  });

  test('suitable meal types put the new and expected sets', () async {
    await sender.send(cmd(OutboxType.setSuitableMealTypes, {'value': [1, 3], 'expected': [3]}));

    verifyPut('/api/recipes/r1/appropriate-for', {'mealTypes': [1, 3], 'expectedMealTypes': [3]});
  });

  test('addIngredient and addStep post with client ids and an idempotency key', () async {
    await sender.send(cmd(OutboxType.addIngredient, {'id': 'i1', 'name': 'Salt', 'quantity': 1.5, 'unit': 'tsp'}));
    await sender.send(cmd(OutboxType.addStep, {'id': 's1', 'instruction': 'Boil'}));

    verifyPost('/api/recipes/r1/ingredients', {'id': 'i1', 'name': 'Salt', 'quantity': 1.5, 'unit': 'tsp'});
    verifyPost('/api/recipes/r1/steps', {'id': 's1', 'instruction': 'Boil'});
  });

  test('updateIngredient and updateStep put the values with their expected counterparts', () async {
    await sender.send(cmd(OutboxType.updateIngredient, {
      'id': 'i1',
      'name': 'Salt',
      'quantity': 2.0,
      'unit': 'tsp',
      'expectedName': 'Salt',
      'expectedQuantity': 1.0,
      'expectedUnit': 'tsp',
    }));
    await sender.send(cmd(OutboxType.updateStep, {'id': 's1', 'instruction': 'B', 'expectedInstruction': 'A'}));

    verifyPut('/api/recipes/r1/ingredients/i1', {
      'name': 'Salt',
      'quantity': 2.0,
      'unit': 'tsp',
      'expectedName': 'Salt',
      'expectedQuantity': 1.0,
      'expectedUnit': 'tsp',
    });
    verifyPut('/api/recipes/r1/steps/s1', {'instruction': 'B', 'expectedInstruction': 'A'});
  });

  test('moveStep posts the direction with the idempotency key (it is not safe to repeat)', () async {
    await sender.send(cmd(OutboxType.moveStep, {'id': 's1', 'direction': 'up'}));

    verifyPost('/api/recipes/r1/steps/s1/move', {'direction': 'up'});
  });

  test('rate posts stars and comment', () async {
    await sender.send(cmd(OutboxType.rate, {'stars': 4, 'comment': 'nice'}));

    verifyPost('/api/recipes/r1/ratings', {'stars': 4, 'comment': 'nice'});
  });

  test('the delete commands call the matching DELETE endpoints', () async {
    when(() => client.deleteJson(any(), headers: any(named: 'headers'))).thenAnswer((_) async => null);

    await sender.send(cmd(OutboxType.deleteRecipe, {'name': 'Soup'}));
    await sender.send(cmd(OutboxType.removeIngredient, {'id': 'i1', 'name': 'Salt'}, target: 'i1'));
    await sender.send(cmd(OutboxType.removeStep, {'id': 's1', 'name': 'Boil'}, target: 's1'));
    await sender.send(cmd(OutboxType.deleteRating, {}));

    for (final path in [
      '/api/recipes/r1',
      '/api/recipes/r1/ingredients/i1',
      '/api/recipes/r1/steps/s1',
      '/api/recipes/r1/ratings',
    ]) {
      verify(() => client.deleteJson(path, headers: any(named: 'headers'))).called(1);
    }
  });

  test('fetchRecipe returns the server JSON for the conflict snapshot', () async {
    when(() => client.getJson('/api/recipes/r1')).thenAnswer((_) async => {'name': 'Theirs'});

    expect(await sender.fetchRecipe('r1'), {'name': 'Theirs'});
  });
}

import '../../api/api_client.dart';
import 'outbox_command.dart';

/// Sends one queued command and can fetch the server's current recipe (for conflict screens).
abstract interface class OutboxSender {
  Future<void> send(OutboxCommand command);

  Future<Map<String, dynamic>?> fetchRecipe(String recipeId);
}

/// Replays commands through the existing recipe endpoints. POSTs carry the command's `Idempotency-Key`;
/// overwriting PUTs carry the value the user saw (`expected…`) so the server can detect a real conflict.
class HttpOutboxSender implements OutboxSender {
  HttpOutboxSender(this._client);

  final ApiClient _client;

  @override
  Future<void> send(OutboxCommand c) async {
    final p = c.payload;
    final recipe = '/api/recipes/${c.recipeId}';
    final key = {'Idempotency-Key': c.idempotencyKey};

    switch (c.type) {
      case OutboxType.createRecipe:
        await _client.postJson('/api/recipes', {
          'id': p['id'],
          'name': p['name'],
          'householdId': p['householdId'],
          'recipeType': p['recipeType'],
          'origin': p['origin'],
          'difficultyLevel': p['difficultyLevel'],
        }, headers: key);
      case OutboxType.rename:
        await _client.putJson(recipe, {'name': p['name'], 'expectedName': p['expectedName']});
      case OutboxType.setType:
        await _client.putJson('$recipe/type', {'recipeType': p['value'], 'expectedValue': p['expected']});
      case OutboxType.setOrigin:
        await _client.putJson('$recipe/origin', {'origin': p['value'], 'expectedValue': p['expected']});
      case OutboxType.setMealsPerCook:
        await _client.putJson('$recipe/meals-per-cook', {'mealsPerCook': p['value'], 'expectedValue': p['expected']});
      case OutboxType.setSeasonality:
        await _client.putJson('$recipe/seasonality', {'seasonality': p['value'], 'expectedValue': p['expected']});
      case OutboxType.setDifficulty:
        await _client.putJson('$recipe/difficulty', {
          'difficultyLevel': p['value'],
          'expectedDifficultyLevel': p['expected'],
          'hasExpectedDifficulty': true,
        });
      case OutboxType.setSuitableMealTypes:
        await _client.putJson('$recipe/appropriate-for', {'mealTypes': p['value'], 'expectedMealTypes': p['expected']});
      case OutboxType.addIngredient:
        await _client.postJson('$recipe/ingredients', {
          'id': p['id'],
          'name': p['name'],
          'quantity': p['quantity'],
          'unit': p['unit'],
        }, headers: key);
      case OutboxType.updateIngredient:
        await _client.putJson('$recipe/ingredients/${p['id']}', {
          'name': p['name'],
          'quantity': p['quantity'],
          'unit': p['unit'],
          'expectedName': p['expectedName'],
          'expectedQuantity': p['expectedQuantity'],
          'expectedUnit': p['expectedUnit'],
        });
      case OutboxType.addStep:
        await _client.postJson('$recipe/steps', {'id': p['id'], 'instruction': p['instruction']}, headers: key);
      case OutboxType.updateStep:
        await _client.putJson('$recipe/steps/${p['id']}', {
          'instruction': p['instruction'],
          'expectedInstruction': p['expectedInstruction'],
        });
      case OutboxType.moveStep:
        await _client.postJson('$recipe/steps/${p['id']}/move', {'direction': p['direction']}, headers: key);
      case OutboxType.rate:
        await _client.postJson('$recipe/ratings', {'stars': p['stars'], 'comment': p['comment']}, headers: key);
      case OutboxType.deleteRecipe:
        await _client.deleteJson(recipe);
      case OutboxType.removeIngredient:
        await _client.deleteJson('$recipe/ingredients/${p['id']}');
      case OutboxType.removeStep:
        await _client.deleteJson('$recipe/steps/${p['id']}');
      case OutboxType.deleteRating:
        await _client.deleteJson('$recipe/ratings');
    }
  }

  @override
  Future<Map<String, dynamic>?> fetchRecipe(String recipeId) async =>
      await _client.getJson('/api/recipes/$recipeId') as Map<String, dynamic>?;
}

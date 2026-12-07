import '../../api/api_exceptions.dart';
import '../../../features/recipes/api/recipe_dto.dart';
import '../../../features/recipes/data/recipes_repository.dart';
import 'http_outbox_sender.dart';
import 'outbox_command.dart';
import 'outbox_repository.dart';

/// What the user can do with an edit that could not be applied. Every choice needs the server's current version of
/// the recipe: the snapshot saved when the 409 came back, or a fresh fetch (which fails offline — nothing changes then).
class ConflictResolver {
  ConflictResolver({required this.repository, required this.outbox, required this.sender});

  final RecipesRepository repository;
  final OutboxRepository outbox;
  final OutboxSender sender;

  /// Keep my change: re-queue it, now "seeing" the server's value, so it overwrites that value.
  Future<void> keepMine(OutboxCommand command) async {
    final server = await _server(command);
    if (server == null) {
      await outbox.park(
        command.id,
        OutboxStatus.rejected,
        errorCode: 'Recipe.NotFound',
        errorMessage: 'The recipe no longer exists on the server.',
      );
      return;
    }

    final payload = _withServerAsExpected(command, server);
    if (payload == null) {
      await outbox.park(
        command.id,
        OutboxStatus.rejected,
        errorCode: command.type == OutboxType.updateStep ? 'Step.NotFound' : 'Ingredient.NotFound',
        errorMessage: 'The item was deleted on the server.',
      );
      return;
    }
    await outbox.requeue(command.id, payload: payload);
  }

  /// Keep the server's version: drop my edits to that field and show the server's value.
  Future<void> keepServer(OutboxCommand command) async {
    final server = await _server(command);
    final chain = [
      for (final c in await outbox.all())
        if (c.recipeId == command.recipeId && c.type == command.type && c.targetId == command.targetId) c,
    ];
    await _dropAndRestore(command.recipeId, chain, server);
  }

  /// Throw away a refused or stale edit — and everything that depended on it.
  Future<void> discard(OutboxCommand command) async {
    final server = await _server(command);
    final all = await outbox.all();
    final dropped = [
      for (final c in all)
        if (c.recipeId == command.recipeId &&
            (command.type == OutboxType.createRecipe ||
                (command.targetId != null && c.targetId == command.targetId) ||
                (command.targetId == null && c.type == command.type)))
          c,
    ];
    await _dropAndRestore(command.recipeId, dropped, server);
  }

  Future<void> _dropAndRestore(String recipeId, List<OutboxCommand> dropped, Map<String, dynamic>? server) async {
    if (server == null) {
      // Gone from the server: nothing left to keep.
      await outbox.deleteAllForRecipe(recipeId);
      await repository.applyPull(upserts: [], removeIds: {recipeId});
      return;
    }

    for (final c in dropped) {
      await outbox.delete(c.id);
    }

    if (!(await outbox.recipeIdsWithCommands()).contains(recipeId)) {
      await repository.applyPull(upserts: [RecipeDto.fromJson(server)], removeIds: {});
      return;
    }

    for (final c in dropped) {
      await repository.restoreFromServer(recipeId, c.type, c.targetId, server);
    }
  }

  /// The snapshot from the 409, or a fresh fetch. Null means the recipe no longer exists (404).
  Future<Map<String, dynamic>?> _server(OutboxCommand command) async {
    final saved = command.serverSnapshot;
    if (saved != null) return saved;
    try {
      return await sender.fetchRecipe(command.recipeId);
    } on ApiProblemException catch (e) {
      if (e.statusCode == 404) return null;
      rethrow;
    }
  }

  /// The command's payload with `expected…` replaced by what the server has now; null when the item is gone.
  Map<String, dynamic>? _withServerAsExpected(OutboxCommand c, Map<String, dynamic> server) {
    final p = {...c.payload};
    Map<String, dynamic>? find(String list) => [
          for (final e in server[list] as List? ?? const []) e as Map<String, dynamic>,
        ].where((e) => e['id'] == c.targetId).firstOrNull;

    switch (c.type) {
      case OutboxType.rename:
        p['expectedName'] = server['name'];
      case OutboxType.setType:
        p['expected'] = server['recipeType'];
      case OutboxType.setOrigin:
        p['expected'] = server['origin'];
      case OutboxType.setMealsPerCook:
        p['expected'] = server['mealsPerCook'];
      case OutboxType.setSeasonality:
        p['expected'] = server['seasonality'];
      case OutboxType.setDifficulty:
        p['expected'] = server['difficultyLevel'];
      case OutboxType.setSuitableMealTypes:
        p['expected'] = [for (final m in server['appropriateForMealTypes'] as List) m as int]..sort();
      case OutboxType.updateIngredient:
        final theirs = find('ingredients');
        if (theirs == null) return null;
        p['expectedName'] = theirs['name'];
        p['expectedQuantity'] = (theirs['quantity'] as num).toDouble();
        p['expectedUnit'] = theirs['unit'] ?? '';
      case OutboxType.updateStep:
        final theirs = find('steps');
        if (theirs == null) return null;
        p['expectedInstruction'] = theirs['instruction'];
      case OutboxType.createRecipe ||
            OutboxType.addIngredient ||
            OutboxType.addStep ||
            OutboxType.moveStep ||
            OutboxType.rate ||
            OutboxType.deleteRecipe ||
            OutboxType.removeIngredient ||
            OutboxType.removeStep ||
            OutboxType.deleteRating:
        break; // These never conflict; nothing to re-base.
    }
    return p;
  }
}

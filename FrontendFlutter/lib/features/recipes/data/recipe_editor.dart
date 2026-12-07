import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/db/app_database.dart';
import '../../../core/sync/outbox/outbox_command.dart';
import '../../../core/sync/outbox/outbox_repository.dart';

/// Every edit the app can make offline: applies it to the local database right away (so the UI updates) and
/// queues the matching command for the next sync. Both happen in one transaction.
///
/// Each overwriting command carries the value the user saw (`expected…`). When an earlier edit of the same field is
/// still queued, "what the user saw" is that edit's value, so a chain A→B→C replays without false conflicts.
class RecipeEditor {
  RecipeEditor(this._db, this._outbox, {required this.userId, Uuid? uuid, DateTime Function()? clock})
      : _uuid = uuid ?? const Uuid(),
        _clock = clock ?? (() => DateTime.now().toUtc());

  final AppDatabase _db;
  final OutboxRepository _outbox;
  final String userId;
  final Uuid _uuid;
  final DateTime Function() _clock;

  /// The household new recipes go to: the most common one among the recipes already on the phone.
  Future<String?> defaultHouseholdId() async {
    final counts = <String, int>{};
    for (final r in await _db.select(_db.recipes).get()) {
      final h = r.householdId;
      if (h != null) counts[h] = (counts[h] ?? 0) + 1;
    }
    if (counts.isEmpty) return null;
    return counts.entries.reduce((a, b) => b.value > a.value ? b : a).key;
  }

  // ---- recipe

  Future<String> createRecipe({
    required String name,
    required String householdId,
    int recipeType = 1,
    int origin = 1,
    int? difficultyLevel,
  }) =>
      _db.transaction(() async {
        final id = _uuid.v4();
        await _db.into(_db.recipes).insert(RecipesCompanion.insert(
              id: id,
              name: name,
              ratingCount: 0,
              recipeType: recipeType,
              origin: origin,
              mealsPerCook: 1,
              appropriateForMealTypes: '',
              seasonality: 0,
              updatedAt: _clock(),
              version: 0,
              difficultyLevel: Value(difficultyLevel),
              householdId: Value(householdId),
            ));
        await _outbox.enqueue(type: OutboxType.createRecipe, recipeId: id, payload: {
          'id': id,
          'name': name,
          'householdId': householdId,
          'recipeType': recipeType,
          'origin': origin,
          'difficultyLevel': difficultyLevel,
        });
        return id;
      });

  Future<void> rename(String recipeId, String name) => _db.transaction(() async {
        final current = (await _recipe(recipeId)).name;
        if (current == name) return;
        final expected = await _expected<String>(recipeId, OutboxType.rename, null, current, key: 'name');
        await _updateRecipe(recipeId, RecipesCompanion(name: Value(name)));
        await _outbox.enqueue(
          type: OutboxType.rename,
          recipeId: recipeId,
          payload: {'name': name, 'expectedName': expected},
        );
      });

  Future<void> setType(String recipeId, int value) =>
      _setScalar(recipeId, OutboxType.setType, value, (r) => r.recipeType, (v) => RecipesCompanion(recipeType: Value(v)));

  Future<void> setOrigin(String recipeId, int value) =>
      _setScalar(recipeId, OutboxType.setOrigin, value, (r) => r.origin, (v) => RecipesCompanion(origin: Value(v)));

  Future<void> setMealsPerCook(String recipeId, int value) => _setScalar(
      recipeId, OutboxType.setMealsPerCook, value, (r) => r.mealsPerCook, (v) => RecipesCompanion(mealsPerCook: Value(v)));

  Future<void> setSeasonality(String recipeId, int value) => _setScalar(
      recipeId, OutboxType.setSeasonality, value, (r) => r.seasonality, (v) => RecipesCompanion(seasonality: Value(v)));

  Future<void> setDifficulty(String recipeId, int? value) => _db.transaction(() async {
        final current = (await _recipe(recipeId)).difficultyLevel;
        if (current == value) return;
        final expected = await _expected<int?>(recipeId, OutboxType.setDifficulty, null, current);
        await _updateRecipe(recipeId, RecipesCompanion(difficultyLevel: Value(value)));
        await _outbox.enqueue(
          type: OutboxType.setDifficulty,
          recipeId: recipeId,
          payload: {'value': value, 'expected': expected},
        );
      });

  Future<void> setSuitableMealTypes(String recipeId, List<int> values) => _db.transaction(() async {
        final next = (values.toSet().toList()..sort());
        final current = _parseMealTypes((await _recipe(recipeId)).appropriateForMealTypes);
        if (_sameList(current, next)) return;
        final last = await _outbox.lastInChain(recipeId, OutboxType.setSuitableMealTypes, null);
        final expected = last == null ? current : [for (final v in last.payload['value'] as List) v as int];
        await _updateRecipe(recipeId, RecipesCompanion(appropriateForMealTypes: Value(next.join(','))));
        await _outbox.enqueue(
          type: OutboxType.setSuitableMealTypes,
          recipeId: recipeId,
          payload: {'value': next, 'expected': expected},
        );
      });

  // ---- ingredients

  Future<String> addIngredient(String recipeId, {required String name, required double quantity, required String unit}) =>
      _db.transaction(() async {
        final id = _uuid.v4();
        final position = await _nextPosition(recipeId);
        await _db.into(_db.recipeIngredients).insert(RecipeIngredientsCompanion.insert(
              id: id,
              recipeId: recipeId,
              name: name,
              quantity: quantity,
              unit: unit,
              position: position,
            ));
        await _outbox.enqueue(
          type: OutboxType.addIngredient,
          recipeId: recipeId,
          targetId: id,
          payload: {'id': id, 'name': name, 'quantity': quantity, 'unit': unit},
        );
        return id;
      });

  Future<void> updateIngredient(
    String recipeId,
    String ingredientId, {
    required String name,
    required double quantity,
    required String unit,
  }) =>
      _db.transaction(() async {
        final row = await (_db.select(_db.recipeIngredients)..where((i) => i.id.equals(ingredientId))).getSingle();
        if (row.name == name && row.quantity == quantity && row.unit == unit) return;
        final last = await _outbox.lastInChain(recipeId, OutboxType.updateIngredient, ingredientId);
        final seen = last?.payload;
        await (_db.update(_db.recipeIngredients)..where((i) => i.id.equals(ingredientId)))
            .write(RecipeIngredientsCompanion(name: Value(name), quantity: Value(quantity), unit: Value(unit)));
        await _outbox.enqueue(
          type: OutboxType.updateIngredient,
          recipeId: recipeId,
          targetId: ingredientId,
          payload: {
            'id': ingredientId,
            'name': name,
            'quantity': quantity,
            'unit': unit,
            'expectedName': seen == null ? row.name : seen['name'],
            'expectedQuantity': seen == null ? row.quantity : (seen['quantity'] as num).toDouble(),
            'expectedUnit': seen == null ? row.unit : seen['unit'],
          },
        );
      });

  // ---- steps

  Future<String> addStep(String recipeId, String instruction) => _db.transaction(() async {
        final id = _uuid.v4();
        final steps = await (_db.select(_db.recipeSteps)..where((s) => s.recipeId.equals(recipeId))).get();
        final order = steps.isEmpty ? 1 : steps.map((s) => s.stepOrder).reduce((a, b) => a > b ? a : b) + 1;
        await _db.into(_db.recipeSteps).insert(
            RecipeStepsCompanion.insert(id: id, recipeId: recipeId, stepOrder: order, instruction: instruction));
        await _outbox.enqueue(
          type: OutboxType.addStep,
          recipeId: recipeId,
          targetId: id,
          payload: {'id': id, 'instruction': instruction},
        );
        return id;
      });

  Future<void> updateStep(String recipeId, String stepId, String instruction) => _db.transaction(() async {
        final row = await (_db.select(_db.recipeSteps)..where((s) => s.id.equals(stepId))).getSingle();
        if (row.instruction == instruction) return;
        final last = await _outbox.lastInChain(recipeId, OutboxType.updateStep, stepId);
        await (_db.update(_db.recipeSteps)..where((s) => s.id.equals(stepId)))
            .write(RecipeStepsCompanion(instruction: Value(instruction)));
        await _outbox.enqueue(
          type: OutboxType.updateStep,
          recipeId: recipeId,
          targetId: stepId,
          payload: {
            'id': stepId,
            'instruction': instruction,
            'expectedInstruction': last == null ? row.instruction : last.payload['instruction'],
          },
        );
      });

  /// [direction] is `up` or `down`. Moving past either end does nothing and queues nothing.
  Future<void> moveStep(String recipeId, String stepId, String direction) => _db.transaction(() async {
        final steps = await (_db.select(_db.recipeSteps)
              ..where((s) => s.recipeId.equals(recipeId))
              ..orderBy([(s) => OrderingTerm(expression: s.stepOrder)]))
            .get();
        final index = steps.indexWhere((s) => s.id == stepId);
        final neighbourIndex = direction == 'up' ? index - 1 : index + 1;
        if (index < 0 || neighbourIndex < 0 || neighbourIndex >= steps.length) return;

        final step = steps[index];
        final neighbour = steps[neighbourIndex];
        await (_db.update(_db.recipeSteps)..where((s) => s.id.equals(step.id)))
            .write(RecipeStepsCompanion(stepOrder: Value(neighbour.stepOrder)));
        await (_db.update(_db.recipeSteps)..where((s) => s.id.equals(neighbour.id)))
            .write(RecipeStepsCompanion(stepOrder: Value(step.stepOrder)));
        await _outbox.enqueue(
          type: OutboxType.moveStep,
          recipeId: recipeId,
          targetId: stepId,
          payload: {'id': stepId, 'direction': direction},
        );
      });

  // ---- rating

  Future<void> rate(String recipeId, {required int stars, String? comment}) => _db.transaction(() async {
        await (_db.delete(_db.recipeRatings)..where((r) => r.recipeId.equals(recipeId) & r.userId.equals(userId))).go();
        await _db.into(_db.recipeRatings).insert(RecipeRatingsCompanion.insert(
              id: 'local-$recipeId-$userId',
              recipeId: recipeId,
              userId: userId,
              stars: stars,
              comment: Value(comment),
              createdAt: _clock(),
            ));
        final ratings = await (_db.select(_db.recipeRatings)..where((r) => r.recipeId.equals(recipeId))).get();
        final average = ratings.fold<int>(0, (sum, r) => sum + r.stars) / ratings.length;
        await _updateRecipe(
          recipeId,
          RecipesCompanion(
            myRatingStars: Value(stars),
            ratingCount: Value(ratings.length),
            averageStars: Value((average * 10).round() / 10),
          ),
        );
        await _outbox.enqueue(
          type: OutboxType.rate,
          recipeId: recipeId,
          payload: {'stars': stars, 'comment': comment},
        );
      });

  // ---- deletes

  /// Removes the recipe from the phone at once. A recipe that never reached the server is simply forgotten; one that
  /// did gets a delete queued, and its other queued edits are dropped (they would only edit something that is going).
  Future<void> deleteRecipe(String recipeId) => _db.transaction(() async {
        final queued = [for (final c in await _outbox.all()) if (c.recipeId == recipeId) c];
        final neverSent = queued.any((c) => c.type == OutboxType.createRecipe && c.firstSentAt == null);
        final name = (await _recipe(recipeId)).name;

        await (_db.delete(_db.recipeIngredients)..where((i) => i.recipeId.equals(recipeId))).go();
        await (_db.delete(_db.recipeSteps)..where((s) => s.recipeId.equals(recipeId))).go();
        await (_db.delete(_db.recipeRatings)..where((r) => r.recipeId.equals(recipeId))).go();
        await (_db.delete(_db.recipes)..where((r) => r.id.equals(recipeId))).go();
        await _outbox.deleteAllForRecipe(recipeId);
        if (!neverSent) {
          await _outbox.enqueue(type: OutboxType.deleteRecipe, recipeId: recipeId, payload: {'name': name});
        }
      });

  Future<void> removeIngredient(String recipeId, String ingredientId) => _db.transaction(() async {
        final row = await (_db.select(_db.recipeIngredients)..where((i) => i.id.equals(ingredientId))).getSingleOrNull();
        if (row == null) return;
        await (_db.delete(_db.recipeIngredients)..where((i) => i.id.equals(ingredientId))).go();
        // An unsent edit of something that is about to disappear would only risk a conflict that blocks the delete.
        await _outbox.deleteChain(recipeId, OutboxType.updateIngredient, ingredientId);
        await _outbox.enqueue(
          type: OutboxType.removeIngredient,
          recipeId: recipeId,
          targetId: ingredientId,
          payload: {'id': ingredientId, 'name': row.name},
        );
      });

  Future<void> removeStep(String recipeId, String stepId) => _db.transaction(() async {
        final row = await (_db.select(_db.recipeSteps)..where((s) => s.id.equals(stepId))).getSingleOrNull();
        if (row == null) return;
        await (_db.delete(_db.recipeSteps)..where((s) => s.id.equals(stepId))).go();
        // The server renumbers the remaining steps 1..n; do the same here so the order matches.
        final rest = await (_db.select(_db.recipeSteps)
              ..where((s) => s.recipeId.equals(recipeId))
              ..orderBy([(s) => OrderingTerm(expression: s.stepOrder)]))
            .get();
        for (var i = 0; i < rest.length; i++) {
          if (rest[i].stepOrder != i + 1) {
            await (_db.update(_db.recipeSteps)..where((s) => s.id.equals(rest[i].id)))
                .write(RecipeStepsCompanion(stepOrder: Value(i + 1)));
          }
        }
        await _outbox.deleteChain(recipeId, OutboxType.updateStep, stepId);
        await _outbox.deleteChain(recipeId, OutboxType.moveStep, stepId);
        await _outbox.enqueue(
          type: OutboxType.removeStep,
          recipeId: recipeId,
          targetId: stepId,
          payload: {'id': stepId, 'name': row.instruction},
        );
      });

  /// Removes the signed-in user's own rating.
  Future<void> deleteMyRating(String recipeId) => _db.transaction(() async {
        await (_db.delete(_db.recipeRatings)..where((r) => r.recipeId.equals(recipeId) & r.userId.equals(userId))).go();
        final ratings = await (_db.select(_db.recipeRatings)..where((r) => r.recipeId.equals(recipeId))).get();
        final average = ratings.isEmpty ? null : ratings.fold<int>(0, (sum, r) => sum + r.stars) / ratings.length;
        await _updateRecipe(
          recipeId,
          RecipesCompanion(
            myRatingStars: const Value(null),
            ratingCount: Value(ratings.length),
            averageStars: Value(average == null ? null : (average * 10).round() / 10),
          ),
        );
        await _outbox.deleteChain(recipeId, OutboxType.rate, null);
        await _outbox.enqueue(type: OutboxType.deleteRating, recipeId: recipeId, payload: const {});
      });

  // ---- helpers

  Future<void> _setScalar(
    String recipeId,
    OutboxType type,
    int value,
    int Function(RecipeRow) read,
    RecipesCompanion Function(int) write,
  ) =>
      _db.transaction(() async {
        final current = read(await _recipe(recipeId));
        if (current == value) return;
        final expected = await _expected<int>(recipeId, type, null, current);
        await _updateRecipe(recipeId, write(value));
        await _outbox.enqueue(type: type, recipeId: recipeId, payload: {'value': value, 'expected': expected});
      });

  /// What the user saw: the newest queued value of this field, or the local value when nothing is queued.
  Future<T> _expected<T>(String recipeId, OutboxType type, String? targetId, T local, {String key = 'value'}) async {
    final last = await _outbox.lastInChain(recipeId, type, targetId);
    return last == null ? local : last.payload[key] as T;
  }

  Future<RecipeRow> _recipe(String id) => (_db.select(_db.recipes)..where((r) => r.id.equals(id))).getSingle();

  Future<void> _updateRecipe(String id, RecipesCompanion values) =>
      (_db.update(_db.recipes)..where((r) => r.id.equals(id))).write(values);

  Future<int> _nextPosition(String recipeId) async {
    final rows = await (_db.select(_db.recipeIngredients)..where((i) => i.recipeId.equals(recipeId))).get();
    return rows.isEmpty ? 0 : rows.map((i) => i.position).reduce((a, b) => a > b ? a : b) + 1;
  }

  static List<int> _parseMealTypes(String csv) =>
      csv.isEmpty ? [] : (csv.split(',').map(int.parse).toList()..sort());

  static bool _sameList(List<int> a, List<int> b) => a.length == b.length && [for (var i = 0; i < a.length; i++) a[i] == b[i]].every((e) => e);
}

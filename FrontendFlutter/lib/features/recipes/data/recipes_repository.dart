import 'package:drift/drift.dart';

import '../../../core/db/app_database.dart';
import '../../../core/sync/outbox/outbox_command.dart';
import '../api/recipe_dto.dart';

class RecipeListItem {
  const RecipeListItem({required this.recipe, required this.ingredientNames});

  final RecipeRow recipe;
  final List<String> ingredientNames;
}

class RecipeDetail {
  const RecipeDetail({required this.recipe, required this.ingredients, required this.steps, required this.ratings});

  final RecipeRow recipe;
  final List<IngredientRow> ingredients;
  final List<StepRow> steps;
  final List<RatingRow> ratings;
}

/// Local recipe store. Screens read only from here; the sync engine writes through [applyPull].
class RecipesRepository {
  RecipesRepository(this._db);

  final AppDatabase _db;

  /// Fires on the first read and whenever any recipe table changes. Watching only `recipes` would miss edits that
  /// touch just a child table (adding an ingredient or step, rating), so the screens would not refresh.
  Stream<void> _anyRecipeDataChange() => _db.customSelect("SELECT 'recipes'", readsFrom: {
        _db.recipes,
        _db.recipeIngredients,
        _db.recipeSteps,
        _db.recipeRatings,
      }).watch();

  /// All recipes, name-sorted in Dart (SQLite NOCASE only folds ASCII; names are often Cyrillic).
  Stream<List<RecipeListItem>> watchAll() => _anyRecipeDataChange().asyncMap((_) async {
        final rows = await _db.select(_db.recipes).get();
        final ingredients = await (_db.select(_db.recipeIngredients)
              ..orderBy([(i) => OrderingTerm(expression: i.position)]))
            .get();
        final byRecipe = <String, List<String>>{};
        for (final i in ingredients) {
          byRecipe.putIfAbsent(i.recipeId, () => []).add(i.name);
        }
        final items = [
          for (final r in rows) RecipeListItem(recipe: r, ingredientNames: byRecipe[r.id] ?? const []),
        ];
        items.sort((a, b) => a.recipe.name.toLowerCase().compareTo(b.recipe.name.toLowerCase()));
        return items;
      });

  Stream<RecipeDetail?> watchDetail(String id) => _anyRecipeDataChange().asyncMap((_) async {
        final row = await (_db.select(_db.recipes)..where((r) => r.id.equals(id))).getSingleOrNull();
        if (row == null) return null;
        final ingredients = await (_db.select(_db.recipeIngredients)
              ..where((i) => i.recipeId.equals(id))
              ..orderBy([(i) => OrderingTerm(expression: i.position)]))
            .get();
        final steps = await (_db.select(_db.recipeSteps)
              ..where((s) => s.recipeId.equals(id))
              ..orderBy([(s) => OrderingTerm(expression: s.stepOrder)]))
            .get();
        final ratings = await (_db.select(_db.recipeRatings)
              ..where((r) => r.recipeId.equals(id))
              ..orderBy([(r) => OrderingTerm(expression: r.createdAt, mode: OrderingMode.desc)]))
            .get();
        return RecipeDetail(recipe: row, ingredients: ingredients, steps: steps, ratings: ratings);
      });
  Future<Set<String>> allIds() async {
    final query = _db.selectOnly(_db.recipes)..addColumns([_db.recipes.id]);
    return {for (final row in await query.get()) row.read(_db.recipes.id)!};
  }

  /// Upserts pulled recipes (replacing their children) and deletes [removeIds], in one transaction.
  Future<void> applyPull({required List<RecipeDto> upserts, required Set<String> removeIds}) =>
      _db.transaction(() async {
        final touched = {...removeIds, for (final r in upserts) r.id}.toList();
        if (touched.isNotEmpty) {
          await (_db.delete(_db.recipeIngredients)..where((t) => t.recipeId.isIn(touched))).go();
          await (_db.delete(_db.recipeSteps)..where((t) => t.recipeId.isIn(touched))).go();
          await (_db.delete(_db.recipeRatings)..where((t) => t.recipeId.isIn(touched))).go();
        }
        if (removeIds.isNotEmpty) {
          await (_db.delete(_db.recipes)..where((t) => t.id.isIn(removeIds.toList()))).go();
        }
        await _db.batch((b) {
          for (final r in upserts) {
            b.insert(_db.recipes, _recipeRow(r), mode: InsertMode.insertOrReplace);
            b.insertAll(_db.recipeIngredients, [
              for (var i = 0; i < r.ingredients.length; i++)
                RecipeIngredientsCompanion.insert(
                  id: r.ingredients[i].id,
                  recipeId: r.id,
                  name: r.ingredients[i].name,
                  quantity: r.ingredients[i].quantity,
                  unit: r.ingredients[i].unit,
                  position: i,
                ),
            ]);
            b.insertAll(_db.recipeSteps, [
              for (final s in r.steps)
                RecipeStepsCompanion.insert(id: s.id, recipeId: r.id, stepOrder: s.order, instruction: s.instruction),
            ]);
            b.insertAll(_db.recipeRatings, [
              for (final x in r.ratings)
                RecipeRatingsCompanion.insert(
                  id: x.id,
                  recipeId: r.id,
                  userId: x.userId,
                  stars: x.stars,
                  comment: Value(x.comment),
                  createdAt: x.createdAt,
                ),
            ]);
          }
        });
      });

  /// Sets (or clears) the photo URL right after an upload or removal succeeded on the server.
  Future<void> setImageUrl(String recipeId, String? url) =>
      (_db.update(_db.recipes)..where((r) => r.id.equals(recipeId))).write(RecipesCompanion(imageUrl: Value(url)));

  RecipesCompanion _recipeRow(RecipeDto r) => RecipesCompanion.insert(
        id: r.id,
        name: r.name,
        averageStars: Value(r.averageStars),
        ratingCount: r.ratingCount,
        imageUrl: Value(r.imageUrl),
        difficultyLevel: Value(r.difficultyLevel),
        recipeType: r.recipeType,
        origin: r.origin,
        mealsPerCook: r.mealsPerCook,
        isImported: Value(r.isImported),
        appropriateForMealTypes: r.appropriateForMealTypes.join(','),
        seasonality: r.seasonality,
        myRatingStars: Value(r.myRatingStars),
        householdId: Value(r.householdId),
        updatedAt: r.updatedAt,
        version: r.version,
      );

  /// Puts the server's value back for one field/item after the user chose to drop their queued edit of it.
  /// [server] is the backend `RecipeDto` JSON.
  Future<void> restoreFromServer(String recipeId, OutboxType type, String? targetId, Map<String, dynamic> server) async {
    Future<void> recipe(RecipesCompanion values) =>
        (_db.update(_db.recipes)..where((r) => r.id.equals(recipeId))).write(values);
    Map<String, dynamic>? item(String list) => [
          for (final e in server[list] as List? ?? const []) e as Map<String, dynamic>,
        ].where((e) => e['id'] == targetId).firstOrNull;

    switch (type) {
      case OutboxType.rename:
        await recipe(RecipesCompanion(name: Value(server['name'] as String)));
      case OutboxType.setType:
        await recipe(RecipesCompanion(recipeType: Value(server['recipeType'] as int)));
      case OutboxType.setOrigin:
        await recipe(RecipesCompanion(origin: Value(server['origin'] as int)));
      case OutboxType.setMealsPerCook:
        await recipe(RecipesCompanion(mealsPerCook: Value(server['mealsPerCook'] as int)));
      case OutboxType.setSeasonality:
        await recipe(RecipesCompanion(seasonality: Value(server['seasonality'] as int)));
      case OutboxType.setDifficulty:
        await recipe(RecipesCompanion(difficultyLevel: Value(server['difficultyLevel'] as int?)));
      case OutboxType.setSuitableMealTypes:
        final types = [for (final m in server['appropriateForMealTypes'] as List) m as int]..sort();
        await recipe(RecipesCompanion(appropriateForMealTypes: Value(types.join(','))));
      case OutboxType.updateIngredient || OutboxType.addIngredient:
        final theirs = item('ingredients');
        final rows = _db.update(_db.recipeIngredients)..where((i) => i.id.equals(targetId!));
        if (theirs == null) {
          await (_db.delete(_db.recipeIngredients)..where((i) => i.id.equals(targetId!))).go();
        } else {
          await rows.write(RecipeIngredientsCompanion(
            name: Value(theirs['name'] as String),
            quantity: Value((theirs['quantity'] as num).toDouble()),
            unit: Value(theirs['unit'] as String? ?? ''),
          ));
        }
      case OutboxType.updateStep || OutboxType.addStep:
        final theirs = item('steps');
        if (theirs == null) {
          await (_db.delete(_db.recipeSteps)..where((s) => s.id.equals(targetId!))).go();
        } else {
          await (_db.update(_db.recipeSteps)..where((s) => s.id.equals(targetId!)))
              .write(RecipeStepsCompanion(instruction: Value(theirs['instruction'] as String)));
        }
      case OutboxType.createRecipe ||
            OutboxType.moveStep ||
            OutboxType.rate ||
            OutboxType.deleteRecipe ||
            OutboxType.removeIngredient ||
            OutboxType.removeStep ||
            OutboxType.deleteRating:
        break; // Nothing field-level to restore; a full replace handles these.
    }
  }
}
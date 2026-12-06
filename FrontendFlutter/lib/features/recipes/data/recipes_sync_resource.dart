import '../../../core/sync/outbox/outbox_command.dart';
import '../../../core/sync/outbox/outbox_repository.dart';
import '../../../core/sync/sync_ports.dart';
import '../api/recipe_dto.dart';
import '../api/recipes_sync_api.dart';
import 'recipes_repository.dart';

class RecipesSyncResource implements SyncResource {
  RecipesSyncResource(this._api, this._repository, this._outbox);

  final RecipesSyncApi _api;
  final RecipesRepository _repository;
  final OutboxRepository _outbox;

  @override
  String get kind => 'recipes';

  @override
  Future<PullBatch> fetchChanges(DateTime? changedSince) async =>
      _toBatch(await _api.fetch(changedSince: changedSince));

  @override
  Future<PullBatch> fetchByIds(List<String> ids) async => _toBatch(await _api.fetch(ids: ids));

  /// Recipes created offline are unknown to the server until pushed; hiding them keeps the engine from
  /// treating them as "deleted on the server" and removing them.
  @override
  Future<Set<String>> localIds() async {
    final ids = await _repository.allIds();
    final createdOffline = {
      for (final c in await _outbox.all())
        if (c.type == OutboxType.createRecipe) c.recipeId,
    };
    return ids.difference(createdOffline);
  }

  @override
  Future<void> commit({required List<PullBatch> batches, required Set<String> removeIds}) async {
    final withEdits = await _outbox.recipeIdsWithCommands();

    // A recipe deleted on the server while it still had queued edits: keep the edits visible as rejected.
    for (final id in removeIds.intersection(withEdits)) {
      await _outbox.rejectAllForRecipe(id, errorCode: 'Recipe.NotFound', errorMessage: 'The recipe was deleted.');
    }

    await _repository.applyPull(
      // Recipes with queued edits keep the phone's version until their queue drains.
      upserts: [
        for (final b in batches)
          for (final r in b.payload as List<RecipeDto>)
            if (!withEdits.contains(r.id)) r,
      ],
      removeIds: removeIds,
    );
  }

  PullBatch _toBatch(RecipeSyncPage page) => PullBatch(
        serverTime: page.serverTime,
        itemIds: [for (final r in page.items) r.id],
        liveIds: page.liveIds,
        payload: page.items,
      );
}

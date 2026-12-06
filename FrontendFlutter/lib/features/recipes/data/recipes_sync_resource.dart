import '../../../core/sync/sync_ports.dart';
import '../api/recipe_dto.dart';
import '../api/recipes_sync_api.dart';
import 'recipes_repository.dart';

class RecipesSyncResource implements SyncResource {
  RecipesSyncResource(this._api, this._repository);

  final RecipesSyncApi _api;
  final RecipesRepository _repository;

  @override
  String get kind => 'recipes';

  @override
  Future<PullBatch> fetchChanges(DateTime? changedSince) async =>
      _toBatch(await _api.fetch(changedSince: changedSince));

  @override
  Future<PullBatch> fetchByIds(List<String> ids) async => _toBatch(await _api.fetch(ids: ids));

  @override
  Future<Set<String>> localIds() => _repository.allIds();

  @override
  Future<void> commit({required List<PullBatch> batches, required Set<String> removeIds}) =>
      _repository.applyPull(
        upserts: [for (final b in batches) ...b.payload as List<RecipeDto>],
        removeIds: removeIds,
      );

  PullBatch _toBatch(RecipeSyncPage page) => PullBatch(
        serverTime: page.serverTime,
        itemIds: [for (final r in page.items) r.id],
        liveIds: page.liveIds,
        payload: page.items,
      );
}

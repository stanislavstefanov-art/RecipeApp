import '../../../core/sync/sync_ports.dart';
import '../api/meal_plan_dto.dart';
import '../api/meal_plan_sync_api.dart';
import 'meal_plan_outbox.dart';
import 'meal_plan_repository.dart';

class MealPlanSyncResource implements SyncResource {
  MealPlanSyncResource(this._api, this._repository, this._outbox);

  final MealPlanSyncApi _api;
  final MealPlanRepository _repository;
  final MealPlanOutbox _outbox;

  @override
  String get kind => 'mealPlans';

  @override
  Future<PullBatch> fetchChanges(DateTime? changedSince) async =>
      _toBatch(await _api.fetch(changedSince: changedSince));

  @override
  Future<PullBatch> fetchByIds(List<String> ids) async => _toBatch(await _api.fetch(ids: ids));

  /// A plan created on the phone and not yet sent is not "deleted on the server", so it is left out.
  @override
  Future<Set<String>> localIds() async => (await _repository.allIds()).difference(await _outbox.planIdsCreatedOffline());

  @override
  Future<void> commit({required List<PullBatch> batches, required Set<String> removeIds}) async {
    final withEdits = await _outbox.planIdsWithCommands();
    await _repository.applyPull(
      // A plan with queued edits keeps the phone's version until its queue drains (so a deleted plan is not brought
      // back by a pull that runs before the delete was sent).
      upserts: [
        for (final b in batches)
          for (final p in b.payload as List<MealPlanDto>)
            if (!withEdits.contains(p.id)) p,
      ],
      removeIds: removeIds.difference(withEdits),
    );
  }

  PullBatch _toBatch(MealPlanSyncPage page) => PullBatch(
        serverTime: page.serverTime,
        itemIds: [for (final p in page.items) p.id],
        liveIds: page.liveIds,
        payload: page.items,
      );
}

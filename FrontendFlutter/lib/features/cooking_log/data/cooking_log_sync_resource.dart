import '../../../core/sync/sync_ports.dart';
import '../api/cooking_log_api.dart';
import '../api/cooking_log_dto.dart';
import 'cooking_log_outbox.dart';
import 'cooking_log_repository.dart';

class CookingLogSyncResource implements SyncResource {
  CookingLogSyncResource(this._api, this._repository, this._outbox);

  final CookingLogApi _api;
  final CookingLogRepository _repository;
  final CookingLogOutbox _outbox;

  @override
  String get kind => 'cookingLog';

  @override
  Future<PullBatch> fetchChanges(DateTime? changedSince) async =>
      _toBatch(await _api.fetch(changedSince: changedSince));

  @override
  Future<PullBatch> fetchByIds(List<String> ids) async => _toBatch(await _api.fetch(ids: ids));

  /// Entries logged offline are unknown to the server until pushed; hiding them keeps the engine from treating them
  /// as "deleted on the server".
  @override
  Future<Set<String>> localIds() async =>
      (await _repository.allIds()).difference(await _outbox.entryIdsLoggedOffline());

  @override
  Future<void> commit({required List<PullBatch> batches, required Set<String> removeIds}) async {
    final withCommands = await _outbox.entryIdsWithCommands();
    await _repository.applyPull(
      // An entry with a queued command (for example a delete not sent yet) keeps the phone's view until it is sent.
      upserts: [
        for (final b in batches)
          for (final e in b.payload as List<CookingLogEntryDto>)
            if (!withCommands.contains(e.id)) e,
      ],
      removeIds: removeIds.difference(withCommands),
    );
  }

  PullBatch _toBatch(CookingLogSyncPage page) => PullBatch(
        serverTime: page.serverTime,
        itemIds: [for (final e in page.items) e.id],
        liveIds: page.liveIds,
        payload: page.items,
      );
}

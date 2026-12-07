import '../../../core/sync/sync_ports.dart';
import '../api/shopping_dto.dart';
import '../api/shopping_sync_api.dart';
import 'shopping_outbox.dart';
import 'shopping_repository.dart';

class ShoppingSyncResource implements SyncResource {
  ShoppingSyncResource(this._api, this._repository, this._outbox);

  final ShoppingSyncApi _api;
  final ShoppingRepository _repository;
  final ShoppingOutbox _outbox;

  @override
  String get kind => 'shoppingLists';

  @override
  Future<PullBatch> fetchChanges(DateTime? changedSince) async =>
      _toBatch(await _api.fetch(changedSince: changedSince));

  @override
  Future<PullBatch> fetchByIds(List<String> ids) async => _toBatch(await _api.fetch(ids: ids));

  /// Lists created offline are unknown to the server until pushed; hiding them keeps the engine from treating them
  /// as "deleted on the server".
  @override
  Future<Set<String>> localIds() async =>
      (await _repository.allIds()).difference(await _outbox.listIdsCreatedOffline());

  @override
  Future<void> commit({required List<PullBatch> batches, required Set<String> removeIds}) async {
    final withEdits = await _outbox.listIdsWithCommands();
    await _repository.applyPull(
      // Lists with queued edits keep the phone's version until their queue drains.
      upserts: [
        for (final b in batches)
          for (final l in b.payload as List<ShoppingListDto>)
            if (!withEdits.contains(l.id)) l,
      ],
      removeIds: removeIds.difference(withEdits),
    );
  }

  PullBatch _toBatch(ShoppingSyncPage page) => PullBatch(
        serverTime: page.serverTime,
        itemIds: [for (final l in page.items) l.id],
        liveIds: page.liveIds,
        payload: page.items,
      );
}

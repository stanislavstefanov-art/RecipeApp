import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/recipes/api/recipes_sync_api.dart';
import '../../features/recipes/data/recipes_sync_resource.dart';
import '../../features/recipes/providers/recipes_providers.dart';
import '../../features/shopping/api/shopping_sync_api.dart';
import '../../features/shopping/data/shopping_outbox.dart';
import '../../features/shopping/data/shopping_repository.dart';
import '../../features/shopping/data/shopping_sync_resource.dart';
import '../api/api_providers.dart';
import '../auth/auth_providers.dart';
import '../db/app_database.dart';
import '../settings/settings_providers.dart';
import 'drift_sync_state_store.dart';
import 'outbox/conflict_resolver.dart';
import 'outbox/http_outbox_sender.dart';
import 'outbox/outbox_command.dart';
import 'outbox/outbox_pusher.dart';
import 'outbox/outbox_repository.dart';
import 'sync_engine.dart';
import 'sync_ports.dart';
import 'sync_schedule.dart';

/// The signed-in user's database. Only read from screens behind the auth redirect.
final databaseProvider = Provider<AppDatabase>((ref) {
  final userId = ref.watch(sessionProvider.select((s) => s?.userId));
  if (userId == null) throw StateError('No signed-in user');
  final db = AppDatabase.forUser(userId);
  ref.onDispose(db.close);
  return db;
});

final outboxRepositoryProvider = Provider<OutboxRepository>((ref) => OutboxRepository(ref.watch(databaseProvider)));

final outboxSenderProvider = Provider<OutboxSender>((ref) => HttpOutboxSender(ref.watch(apiClientProvider)));

final shoppingOutboxProvider = Provider<ShoppingOutbox>((ref) => ShoppingOutbox(ref.watch(databaseProvider)));

final shoppingRepositoryProvider = Provider<ShoppingRepository>(
  (ref) => ShoppingRepository(ref.watch(databaseProvider), ref.watch(shoppingOutboxProvider)),
);

final shoppingSenderProvider = Provider<ShoppingSender>((ref) => HttpShoppingSender(ref.watch(apiClientProvider)));

final outboxCountsProvider = StreamProvider<OutboxCounts>((ref) => ref.watch(outboxRepositoryProvider).watchCounts());

final recipeOutboxStatesProvider =
    StreamProvider<Map<String, RecipeOutboxState>>((ref) => ref.watch(outboxRepositoryProvider).watchRecipeStates());

final parkedCommandsProvider =
    StreamProvider<List<OutboxCommand>>((ref) => ref.watch(outboxRepositoryProvider).watchParked());

final conflictResolverProvider = Provider<ConflictResolver>((ref) => ConflictResolver(
      repository: ref.watch(recipesRepositoryProvider),
      outbox: ref.watch(outboxRepositoryProvider),
      sender: ref.watch(outboxSenderProvider),
    ));

final syncStateStoreProvider = Provider<SyncStateStore>((ref) => DriftSyncStateStore(ref.watch(databaseProvider)));

final syncEngineProvider = Provider<SyncEngine>((ref) {
  final hours = ref.watch(settingsProvider.select((s) => s.pullIntervalHours));
  return SyncEngine(
    resources: [
      RecipesSyncResource(
        RecipesSyncApi(ref.watch(apiClientProvider)),
        ref.watch(recipesRepositoryProvider),
        ref.watch(outboxRepositoryProvider),
      ),
      ShoppingSyncResource(
        ShoppingSyncApi(ref.watch(apiClientProvider)),
        ref.watch(shoppingRepositoryProvider),
        ref.watch(shoppingOutboxProvider),
      ),
    ],
    state: ref.watch(syncStateStoreProvider),
    schedule: SyncSchedule(interval: Duration(hours: hours)),
    push: () async {
      final recipes = await OutboxPusher(ref.read(outboxRepositoryProvider), ref.read(outboxSenderProvider)).push();
      final shopping = await ShoppingPusher(ref.read(shoppingOutboxProvider), ref.read(shoppingSenderProvider)).push();
      return PushResult(
        sent: recipes.sent + shopping.sent,
        conflicts: recipes.conflicts,
        rejected: recipes.rejected + shopping.rejected,
        drainedRecipeIds: recipes.drainedRecipeIds,
        drainedListIds: shopping.drainedListIds,
      );
    },
    oldestPendingAt: () async {
      final a = await ref.read(outboxRepositoryProvider).oldestPendingCreatedAt();
      final b = await ref.read(shoppingOutboxProvider).oldestPendingCreatedAt();
      if (a == null) return b;
      if (b == null) return a;
      return a.isBefore(b) ? a : b;
    },
  );
});

class SyncStatus {
  const SyncStatus({required this.meta, this.running = false});

  final SyncMeta meta;
  final bool running;
}

final syncControllerProvider = AsyncNotifierProvider<SyncController, SyncStatus>(SyncController.new);

class SyncController extends AsyncNotifier<SyncStatus> {
  @override
  Future<SyncStatus> build() async => SyncStatus(meta: await ref.watch(syncStateStoreProvider).readMeta());

  /// [manual] = pull-to-refresh / "Sync now": ignores the schedule and back-off.
  Future<SyncRunResult> sync({bool manual = false, bool afterEdit = false}) async {
    final store = ref.read(syncStateStoreProvider);
    state = AsyncData(SyncStatus(meta: state.value?.meta ?? await store.readMeta(), running: manual));
    final result = await ref.read(syncEngineProvider).run(manual: manual, afterEdit: afterEdit);
    state = AsyncData(SyncStatus(meta: await store.readMeta()));
    return result;
  }
}

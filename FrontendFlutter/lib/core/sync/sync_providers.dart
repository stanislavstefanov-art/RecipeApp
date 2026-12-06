import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/recipes/api/recipes_sync_api.dart';
import '../../features/recipes/data/recipes_sync_resource.dart';
import '../../features/recipes/providers/recipes_providers.dart';
import '../api/api_providers.dart';
import '../auth/auth_providers.dart';
import '../db/app_database.dart';
import '../settings/settings_providers.dart';
import 'drift_sync_state_store.dart';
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
    ],
    state: ref.watch(syncStateStoreProvider),
    schedule: SyncSchedule(interval: Duration(hours: hours)),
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
  Future<SyncRunResult> sync({bool manual = false}) async {
    final store = ref.read(syncStateStoreProvider);
    state = AsyncData(SyncStatus(meta: state.value?.meta ?? await store.readMeta(), running: manual));
    final result = await ref.read(syncEngineProvider).run(manual: manual);
    state = AsyncData(SyncStatus(meta: await store.readMeta()));
    return result;
  }
}

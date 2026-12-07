import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/cooking_log/api/cooking_log_api.dart';
import '../../features/cooking_log/data/cooking_log_outbox.dart';
import '../../features/cooking_log/data/cooking_log_repository.dart';
import '../../features/cooking_log/data/cooking_log_sync_resource.dart';
import '../../features/expenses/api/expense_sync_api.dart';
import '../../features/expenses/data/expense_outbox.dart';
import '../../features/expenses/data/expense_repository.dart';
import '../../features/meal_plans/api/meal_plan_sync_api.dart';
import '../../features/meal_plans/data/meal_plan_outbox.dart';
import '../../features/meal_plans/data/meal_plan_repository.dart';
import '../../features/meal_plans/data/meal_plan_sync_resource.dart';
import '../../features/people/data/reference_repository.dart';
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

final cookingLogOutboxProvider = Provider<CookingLogOutbox>((ref) => CookingLogOutbox(ref.watch(databaseProvider)));

final cookingLogRepositoryProvider = Provider<CookingLogRepository>(
  (ref) => CookingLogRepository(ref.watch(databaseProvider), ref.watch(cookingLogOutboxProvider)),
);

final cookingLogApiProvider = Provider<CookingLogApi>((ref) => CookingLogApi(ref.watch(apiClientProvider)));

final cookingLogSenderProvider = Provider<CookingLogSender>((ref) => HttpCookingLogSender(ref.watch(apiClientProvider)));

final mealPlanOutboxProvider = Provider<MealPlanOutbox>((ref) => MealPlanOutbox(ref.watch(databaseProvider)));

final mealPlanRepositoryProvider = Provider<MealPlanRepository>(
  (ref) => MealPlanRepository(ref.watch(databaseProvider), ref.watch(mealPlanOutboxProvider)),
);

final mealPlanSenderProvider = Provider<MealPlanSender>((ref) => HttpMealPlanSender(ref.watch(apiClientProvider)));

final referenceRepositoryProvider = Provider<ReferenceRepository>((ref) => ReferenceRepository(ref.watch(databaseProvider)));

final expenseOutboxProvider = Provider<ExpenseOutbox>((ref) => ExpenseOutbox(ref.watch(databaseProvider)));

final expenseRepositoryProvider = Provider<ExpenseRepository>((ref) => ExpenseRepository(
      ref.watch(databaseProvider),
      ref.watch(expenseOutboxProvider),
      ref.watch(shoppingOutboxProvider),
    ));

final expenseSenderProvider = Provider<ExpenseSender>((ref) => HttpExpenseSender(ref.watch(apiClientProvider)));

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
      CookingLogSyncResource(
        ref.watch(cookingLogApiProvider),
        ref.watch(cookingLogRepositoryProvider),
        ref.watch(cookingLogOutboxProvider),
      ),
      MealPlanSyncResource(
        MealPlanSyncApi(ref.watch(apiClientProvider)),
        ref.watch(mealPlanRepositoryProvider),
        ref.watch(mealPlanOutboxProvider),
      ),
      ExpenseSyncResource(
        ExpenseSyncApi(ref.watch(apiClientProvider)),
        ref.watch(expenseRepositoryProvider),
        ref.watch(expenseOutboxProvider),
      ),
      ReferenceSyncResource(ReferenceApi(ref.watch(apiClientProvider)), ref.watch(referenceRepositoryProvider)),
    ],
    state: ref.watch(syncStateStoreProvider),
    schedule: SyncSchedule(interval: Duration(hours: hours)),
    push: () async {
      final recipes = await OutboxPusher(ref.read(outboxRepositoryProvider), ref.read(outboxSenderProvider)).push();
      final shopping = await ShoppingPusher(ref.read(shoppingOutboxProvider), ref.read(shoppingSenderProvider)).push();
      final cooking = await CookingLogPusher(ref.read(cookingLogOutboxProvider), ref.read(cookingLogSenderProvider)).push();
      final plans = await MealPlanPusher(ref.read(mealPlanOutboxProvider), ref.read(mealPlanSenderProvider)).push();
      final expenses = await ExpensePusher(ref.read(expenseOutboxProvider), ref.read(expenseSenderProvider)).push();
      return PushResult(
        sent: recipes.sent + shopping.sent + cooking.sent + plans.sent + expenses.sent,
        conflicts: recipes.conflicts,
        rejected: recipes.rejected + shopping.rejected + cooking.rejected + plans.rejected + expenses.rejected,
        drainedRecipeIds: recipes.drainedRecipeIds,
        drainedListIds: shopping.drainedListIds,
      );
    },
    oldestPendingAt: () async {
      final times = [
        await ref.read(outboxRepositoryProvider).oldestPendingCreatedAt(),
        await ref.read(shoppingOutboxProvider).oldestPendingCreatedAt(),
        await ref.read(cookingLogOutboxProvider).oldestPendingCreatedAt(),
        await ref.read(mealPlanOutboxProvider).oldestPendingCreatedAt(),
        await ref.read(expenseOutboxProvider).oldestPendingCreatedAt(),
      ].whereType<DateTime>().toList()
        ..sort();
      return times.isEmpty ? null : times.first;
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

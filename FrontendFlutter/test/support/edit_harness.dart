import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:recipes_flutter/core/auth/auth_providers.dart';
import 'package:recipes_flutter/core/auth/user_profile.dart';
import 'package:recipes_flutter/core/db/app_database.dart';
import 'package:recipes_flutter/core/l10n/app_localizations.dart';
import 'package:recipes_flutter/core/sync/outbox/conflict_resolver.dart';
import 'package:recipes_flutter/core/sync/outbox/http_outbox_sender.dart';
import 'package:recipes_flutter/core/sync/outbox/outbox_command.dart';
import 'package:recipes_flutter/core/sync/outbox/outbox_repository.dart';
import 'package:recipes_flutter/core/sync/sync_engine.dart';
import 'package:recipes_flutter/core/sync/sync_ports.dart';
import 'package:recipes_flutter/core/sync/sync_providers.dart';
import 'package:recipes_flutter/features/cooking_log/data/cooking_log_outbox.dart';
import 'package:recipes_flutter/features/cooking_log/data/cooking_log_repository.dart';
import 'package:recipes_flutter/features/people/data/reference_repository.dart';
import 'package:recipes_flutter/features/recipes/data/recipe_editor.dart';
import 'package:recipes_flutter/features/recipes/data/recipes_repository.dart';
import 'package:recipes_flutter/features/recipes/providers/recipe_edit_providers.dart';
import 'package:recipes_flutter/features/recipes/providers/recipes_providers.dart';

class FakeSyncController extends SyncController {
  @override
  Future<SyncStatus> build() async => SyncStatus(meta: SyncMeta(lastSuccessAt: DateTime.now().toUtc()));

  @override
  Future<SyncRunResult> sync({bool manual = false, bool afterEdit = false}) async =>
      const SyncRunResult(SyncRunStatus.synced);
}

/// No timer: widget tests must not leave the 2-minute edit-push timer pending.
class NoopEditScheduler extends EditSyncScheduler {
  NoopEditScheduler() : super(() async => null);

  int edits = 0;

  @override
  void noteEdit() => edits++;
}

class FakeSender implements OutboxSender {
  Map<String, dynamic>? server;
  Object? fetchError;

  @override
  Future<void> send(OutboxCommand command) async {}

  @override
  Future<Map<String, dynamic>?> fetchRecipe(String recipeId) async {
    if (fetchError != null) throw fetchError!;
    return server;
  }
}

/// The person the signed-in user is linked to, as a test sets it.
class FakePersonLookup implements UserPersonLookup {
  String? mine;

  @override
  Future<String?> personId() async => mine;
}

/// A real in-memory database with the real editor, outbox and resolver behind the Riverpod providers.
class EditHarness {
  EditHarness._(this.db) {
    repo = RecipesRepository(db);
    outbox = OutboxRepository(db);
    editor = RecipeEditor(db, outbox, userId: 'me');
    sender = FakeSender();
    resolver = ConflictResolver(repository: repo, outbox: outbox, sender: sender);
    scheduler = NoopEditScheduler();
    cookingLogOutbox = CookingLogOutbox(db);
    cookingLog = CookingLogRepository(db, cookingLogOutbox);
  }

  factory EditHarness.create() => EditHarness._(AppDatabase(NativeDatabase.memory()));

  final AppDatabase db;
  late final RecipesRepository repo;
  late final OutboxRepository outbox;
  late final RecipeEditor editor;
  late final FakeSender sender;
  late final ConflictResolver resolver;
  late final NoopEditScheduler scheduler;
  late final CookingLogOutbox cookingLogOutbox;
  late final CookingLogRepository cookingLog;
  final personLookup = FakePersonLookup();

  List<Override> get overrides => overridesWith();

  /// The standard overrides; pass [resolver] to substitute a different conflict resolver (a provider can only be
  /// overridden once per container, so this must replace the default rather than add a second override).
  List<Override> overridesWith({ConflictResolver? conflictResolver}) => [
        recipesRepositoryProvider.overrideWithValue(repo),
        cookingLogRepositoryProvider.overrideWithValue(cookingLog),
        referenceRepositoryProvider.overrideWithValue(ReferenceRepository(db)),
        userPersonLookupProvider.overrideWithValue(personLookup),
        cookingLogOutboxProvider.overrideWithValue(cookingLogOutbox),
        recipeEditorProvider.overrideWithValue(editor),
        editSyncSchedulerProvider.overrideWithValue(scheduler),
        outboxCountsProvider.overrideWith((ref) => outbox.watchCounts()),
        recipeOutboxStatesProvider.overrideWith((ref) => outbox.watchRecipeStates()),
        parkedCommandsProvider.overrideWith((ref) => outbox.watchParked()),
        conflictResolverProvider.overrideWithValue(conflictResolver ?? resolver),
        syncControllerProvider.overrideWith(FakeSyncController.new),
      ];

  /// A failed test can leave streams open; do not let that hang the teardown.
  Future<void> dispose() => db.close().timeout(const Duration(seconds: 2), onTimeout: () {});
}

/// Pumps [routes] under a real GoRouter so `context.go(...)` works.
Future<GoRouter> pumpRouted(
  WidgetTester tester,
  List<RouteBase> routes,
  String initialLocation,
  List<Override> overrides, {
  String locale = 'en',
}) async {
  final router = GoRouter(initialLocation: initialLocation, routes: routes);
  await tester.pumpWidget(ProviderScope(
    overrides: overrides,
    child: MaterialApp.router(
      locale: Locale(locale),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      routerConfig: router,
    ),
  ));
  await tester.pumpAndSettle();
  return router;
}

/// Unmounts the tree and lets drift's zero-duration stream-cleanup timers fire.
Future<void> unmountAll(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(milliseconds: 1));
}

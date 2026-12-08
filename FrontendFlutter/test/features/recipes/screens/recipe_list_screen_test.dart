import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipes_flutter/core/db/app_database.dart';
import 'package:recipes_flutter/core/sync/sync_engine.dart';
import 'package:recipes_flutter/core/sync/sync_ports.dart';
import 'package:recipes_flutter/core/sync/sync_providers.dart';
import 'package:recipes_flutter/features/recipes/data/recipes_repository.dart';
import 'package:recipes_flutter/features/recipes/providers/recipes_providers.dart';
import 'package:recipes_flutter/features/recipes/screens/recipe_list_screen.dart';

import '../../../support/pump_app.dart';
import '../../../support/recipe_fixtures.dart';

class _FakeSyncController extends SyncController {
  _FakeSyncController(this.meta);

  final SyncMeta meta;

  @override
  Future<SyncStatus> build() async => SyncStatus(meta: meta);

  @override
  Future<SyncRunResult> sync({bool manual = false, bool afterEdit = false}) async => const SyncRunResult(SyncRunStatus.synced);
}

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<void> pump(WidgetTester tester, {SyncMeta meta = const SyncMeta()}) => pumpScreen(
        tester,
        const RecipeListScreen(),
        overrides: [
          recipesRepositoryProvider.overrideWithValue(RecipesRepository(db)),
          syncControllerProvider.overrideWith(() => _FakeSyncController(meta)),
        ],
      );

  testWidgets('shows recipes and filters by ingredient', (tester) async {
    await RecipesRepository(db).applyPull(upserts: [
      recipeDto(id: '1', name: 'Soup', ingredients: ['Carrot']),
      recipeDto(id: '2', name: 'Salad', ingredients: ['Feta']),
    ], removeIds: {});

    await pump(tester, meta: SyncMeta(lastSuccessAt: DateTime.now().toUtc()));
    await tester.pumpAndSettle();
    expect(find.text('Soup'), findsOneWidget);
    expect(find.text('Salad'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('recipe-search')), 'feta');
    await tester.pumpAndSettle();
    expect(find.text('Soup'), findsNothing);
    expect(find.text('Salad'), findsOneWidget);

    await unmountScreen(tester);
  });

  testWidgets('the filter sheet narrows the list, shows how many are set, and clears', (tester) async {
    await RecipesRepository(db).applyPull(upserts: [
      recipeDto(id: '1', name: 'Soup', recipeType: 1),
      recipeDto(id: '2', name: 'Salad', recipeType: 2, isImported: true),
    ], removeIds: {});
    await pump(tester, meta: SyncMeta(lastSuccessAt: DateTime.now().toUtc()));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('recipe-filter')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('filter-source')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Imported').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('filter-apply')));
    await tester.pumpAndSettle();

    expect(find.text('Soup'), findsNothing);
    expect(find.text('Salad'), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('recipe-filter')), matching: find.text('1')), findsOneWidget);

    await tester.tap(find.byKey(const Key('recipe-filter')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('filter-clear')));
    await tester.pumpAndSettle();

    expect(find.text('Soup'), findsOneWidget);
    expect(find.text('Salad'), findsOneWidget);
    await unmountScreen(tester);
  });

  testWidgets('a filter that matches nothing says so and can be cleared from there', (tester) async {
    await RecipesRepository(db).applyPull(upserts: [recipeDto(id: '1', name: 'Soup', averageStars: 2)], removeIds: {});
    await pump(tester, meta: SyncMeta(lastSuccessAt: DateTime.now().toUtc()));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('recipe-filter')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('filter-stars')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('5 stars and up').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('filter-apply')));
    await tester.pumpAndSettle();

    expect(find.text('Soup'), findsNothing);
    await tester.tap(find.byKey(const Key('filter-clear-inline')));
    await tester.pumpAndSettle();
    expect(find.text('Soup'), findsOneWidget);
    await unmountScreen(tester);
  });

  testWidgets('empty after a successful sync shows the empty state', (tester) async {
    await pump(tester, meta: SyncMeta(lastSuccessAt: DateTime.now().toUtc()));
    await tester.pumpAndSettle();
    expect(find.text('No recipes yet.'), findsOneWidget);

    await unmountScreen(tester);
  });

  testWidgets('empty before any sync shows loading', (tester) async {
    await pump(tester);
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await unmountScreen(tester);
  });

  testWidgets('empty after a failed first sync shows error with retry', (tester) async {
    await pump(tester, meta: const SyncMeta(lastOutcome: SyncOutcome.failed));
    await tester.pumpAndSettle();
    expect(find.text('Retry'), findsOneWidget);

    await unmountScreen(tester);
  });
}

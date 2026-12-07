import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:recipes_flutter/core/api/api_exceptions.dart';
import 'package:recipes_flutter/core/db/app_database.dart';
import 'package:recipes_flutter/core/sync/outbox/outbox_command.dart';
import 'package:recipes_flutter/core/sync/sync_engine.dart';
import 'package:recipes_flutter/core/sync/sync_providers.dart';
import 'package:recipes_flutter/features/meal_plans/api/meal_plan_dto.dart';
import 'package:recipes_flutter/features/meal_plans/data/meal_plan_outbox.dart';
import 'package:recipes_flutter/features/meal_plans/data/meal_plan_repository.dart';
import 'package:recipes_flutter/features/recipes/data/recipes_repository.dart';
import 'package:recipes_flutter/features/recipes/providers/recipe_edit_providers.dart';
import 'package:recipes_flutter/features/recipes/providers/recipes_providers.dart';
import 'package:recipes_flutter/features/shopping/api/list_fill_api.dart';
import 'package:recipes_flutter/features/shopping/api/shopping_dto.dart';
import 'package:recipes_flutter/features/shopping/data/shopping_outbox.dart';
import 'package:recipes_flutter/features/shopping/data/shopping_repository.dart';
import 'package:recipes_flutter/features/shopping/providers/shopping_providers.dart';
import 'package:recipes_flutter/features/shopping/screens/shopping_list_screen.dart';

import '../../../support/edit_harness.dart';
import '../../../support/recipe_fixtures.dart';

class _FakeFill implements ListFillApi {
  final List<String> calls = [];
  Object? error;

  @override
  Future<void> addRecipe(String listId, String recipeId) async {
    calls.add('recipe:$listId:$recipeId');
    if (error != null) throw error!;
  }

  @override
  Future<void> addMealPlan(String listId, String planId) async {
    calls.add('plan:$listId:$planId');
    if (error != null) throw error!;
  }
}

class _CountingSync extends FakeSyncController {
  static int syncs = 0;

  @override
  Future<SyncRunResult> sync({bool manual = false, bool afterEdit = false}) async {
    syncs++;
    return super.sync(manual: manual, afterEdit: afterEdit);
  }
}

void main() {
  late AppDatabase db;
  late ShoppingRepository shopping;
  late ShoppingOutbox shoppingOutbox;
  late RecipesRepository recipes;
  late MealPlanRepository plans;
  late _FakeFill fill;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    shoppingOutbox = ShoppingOutbox(db);
    shopping = ShoppingRepository(db, shoppingOutbox);
    recipes = RecipesRepository(db);
    plans = MealPlanRepository(db, MealPlanOutbox(db));
    fill = _FakeFill();
    _CountingSync.syncs = 0;
    await shopping.applyPull(
        upserts: [ShoppingListDto(id: 'l1', name: 'Weekend', householdId: 'h1', updatedAt: DateTime.utc(2026, 12, 7), items: const [])],
        removeIds: {});
    await recipes.applyPull(upserts: [recipeDto(id: 'r1', name: 'Lentil stew')], removeIds: {});
    await plans.applyPull(
        upserts: [MealPlanDto(id: 'p1', name: 'Week 50', householdId: 'h1', updatedAt: DateTime.utc(2026, 12, 7), entries: const [])],
        removeIds: {});
  });
  tearDown(() => db.close().timeout(const Duration(seconds: 2), onTimeout: () {}));

  final routes = [
    GoRoute(path: '/shopping', builder: (_, _) => const Scaffold(body: Text('lists'))),
    GoRoute(path: '/shopping/:id', builder: (_, s) => ShoppingListScreen(listId: s.pathParameters['id']!)),
  ];

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final List<Override> overrides = [
      shoppingRepositoryProvider.overrideWithValue(shopping),
      shoppingOutboxProvider.overrideWithValue(shoppingOutbox),
      recipesRepositoryProvider.overrideWithValue(recipes),
      mealPlanRepositoryProvider.overrideWithValue(plans),
      listFillApiProvider.overrideWithValue(fill),
      editSyncSchedulerProvider.overrideWithValue(NoopEditScheduler()),
      shoppingHouseholdProvider.overrideWithValue(() async => 'h1'),
      syncControllerProvider.overrideWith(_CountingSync.new),
      outboxCountsProvider.overrideWith((ref) => Stream.value(const OutboxCounts(pending: 0, parked: 0))),
    ];
    await pumpRouted(tester, routes, '/shopping/l1', overrides);
  }

  Future<void> choose(WidgetTester tester, {required bool plan, required String name}) async {
    await tester.tap(find.byKey(const Key('fill-list')));
    await tester.pumpAndSettle();
    if (plan) {
      await tester.tap(find.text('Meal plan').first);
      await tester.pumpAndSettle();
    }
    await tester.tap(find.byKey(Key(plan ? 'fill-plan' : 'fill-recipe')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(name).last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('fill-go')));
    await tester.pumpAndSettle();
  }

  testWidgets('adding a recipe syncs first, calls the server, syncs again and confirms', (tester) async {
    await open(tester);

    await choose(tester, plan: false, name: 'Lentil stew');

    expect(fill.calls, ['recipe:l1:r1']);
    expect(_CountingSync.syncs, 2, reason: 'push pending changes before, pull the result after');
    expect(find.text('Added to the list.'), findsOneWidget);
    await unmountAll(tester);
  });

  testWidgets('adding a whole meal plan uses the plan route', (tester) async {
    await open(tester);

    await choose(tester, plan: true, name: 'Week 50');

    expect(fill.calls, ['plan:l1:p1']);
    await unmountAll(tester);
  });

  testWidgets('offline shows one plain line and no confirmation; Add stays off until something is chosen', (tester) async {
    fill.error = const NetworkException();
    await open(tester);

    await tester.tap(find.byKey(const Key('fill-list')));
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(find.byKey(const Key('fill-go'))).onPressed, isNull);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(fill.calls, isEmpty);

    await choose(tester, plan: false, name: 'Lentil stew');

    expect(find.text('Cannot reach the server. Check your connection.'), findsOneWidget);
    expect(find.text('Added to the list.'), findsNothing);
    await unmountAll(tester);
  });
}

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:recipes_flutter/core/db/app_database.dart';
import 'package:recipes_flutter/core/sync/outbox/outbox_command.dart';
import 'package:recipes_flutter/core/sync/sync_providers.dart';
import 'package:recipes_flutter/features/meal_plans/api/meal_plan_dto.dart';
import 'package:recipes_flutter/features/meal_plans/data/meal_plan_outbox.dart';
import 'package:recipes_flutter/features/meal_plans/data/meal_plan_repository.dart';
import 'package:recipes_flutter/features/meal_plans/screens/meal_plan_screen.dart';
import 'package:recipes_flutter/features/meal_plans/screens/meal_plans_screen.dart';
import 'package:recipes_flutter/features/recipes/providers/recipe_edit_providers.dart';

import '../../support/edit_harness.dart';

MealPlanEntryDto meal(String id, String date, int type, String recipe, {List<String> people = const []}) =>
    MealPlanEntryDto(
      id: id,
      recipeId: 'r-$id',
      recipeName: recipe,
      plannedDate: date,
      mealType: type,
      scope: 1,
      people: people,
    );

MealPlanDto plan({String id = 'p1', String name = 'Week 1', List<MealPlanEntryDto> entries = const []}) =>
    MealPlanDto(id: id, name: name, householdId: 'h1', updatedAt: DateTime.utc(2026, 12, 7), entries: entries);

void main() {
  late AppDatabase db;
  late MealPlanOutbox outbox;
  late MealPlanRepository repo;
  late NoopEditScheduler scheduler;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    outbox = MealPlanOutbox(db);
    repo = MealPlanRepository(db, outbox);
    scheduler = NoopEditScheduler();
  });
  tearDown(() => db.close().timeout(const Duration(seconds: 2), onTimeout: () {}));

  final routes = [
    GoRoute(path: '/recipes', builder: (_, _) => const Scaffold(body: Text('recipes page')), routes: [
      GoRoute(path: ':id', builder: (_, s) => Scaffold(body: Text('recipe ${s.pathParameters['id']}'))),
    ]),
    GoRoute(
      path: '/plans',
      builder: (_, _) => const MealPlansScreen(),
      routes: [
        GoRoute(
          path: ':id',
          builder: (_, s) => MealPlanScreen(planId: s.pathParameters['id']!, clock: () => DateTime(2026, 12, 8)),
        ),
      ],
    ),
  ];

  List<Override> overrides() => [
        mealPlanRepositoryProvider.overrideWithValue(repo),
        mealPlanOutboxProvider.overrideWithValue(outbox),
        editSyncSchedulerProvider.overrideWithValue(scheduler),
        syncControllerProvider.overrideWith(FakeSyncController.new),
        outboxCountsProvider.overrideWith((ref) => Stream.value(const OutboxCounts(pending: 0, parked: 0))),
      ];

  Future<void> open(WidgetTester tester, String location, {String locale = 'en'}) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpRouted(tester, routes, location, overrides(), locale: locale);
  }

  final fullPlan = plan(entries: [
    meal('a', '2026-12-07', 3, 'Soup', people: ['Elena', 'Milo']),
    meal('b', '2026-12-08', 1, 'Pancakes'),
    meal('c', '2026-12-08', 3, 'Stew'),
  ]);

  group('plans screen', () {
    testWidgets('shows the empty state', (tester) async {
      await open(tester, '/plans');

      expect(find.text('No meal plans yet'), findsOneWidget);
      await unmountAll(tester);
    });

    testWidgets('lists plans with their range and opens one', (tester) async {
      await repo.applyPull(upserts: [fullPlan], removeIds: {});
      await open(tester, '/plans');

      expect(find.text('Week 1'), findsOneWidget);
      expect(find.textContaining('3 meals'), findsOneWidget);

      await tester.tap(find.byKey(const Key('plan-p1')));
      await tester.pumpAndSettle();
      expect(find.text('Soup'), findsOneWidget);
      await unmountAll(tester);
    });

    testWidgets('a refused change is shown with its reason and stays until dismissed', (tester) async {
      await repo.applyPull(upserts: [fullPlan], removeIds: {});
      await repo.swapEntries('p1', 'a', 'b');
      final id = (await outbox.all()).single.id;
      await outbox.reject(id, 'Meal plan entry was not found.');
      await open(tester, '/plans');

      expect(find.byKey(const Key('plans-rejected')), findsOneWidget);
      expect(find.textContaining('Swap meals — Meal plan entry was not found.'), findsOneWidget);

      await tester.tap(find.byKey(Key('plan-dismiss-$id')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('plans-rejected')), findsNothing);
      expect(await outbox.all(), isEmpty);
      await unmountAll(tester);
    });

    testWidgets('renders in Bulgarian', (tester) async {
      await open(tester, '/plans', locale: 'bg');

      expect(find.text('Менюта'), findsOneWidget);
      expect(find.text('Още няма менюта'), findsOneWidget);
      await unmountAll(tester);
    });
  });

  group('plan screen', () {
    setUp(() async => repo.applyPull(upserts: [fullPlan], removeIds: {}));

    testWidgets('groups meals by day, marks today, shows meal type and who eats', (tester) async {
      await open(tester, '/plans/p1');

      expect(find.byKey(const Key('day-2026-12-07')), findsOneWidget);
      expect(find.textContaining('Today'), findsOneWidget);
      expect(tester.widget<Text>(find.byKey(const Key('day-2026-12-08'))).data, contains('Today'));
      expect(find.text('Dinner · Elena, Milo'), findsOneWidget);
      expect(find.text('Breakfast'), findsOneWidget);
      await unmountAll(tester);
    });

    testWidgets('tapping a meal opens its recipe', (tester) async {
      await open(tester, '/plans/p1');

      await tester.tap(find.byKey(const Key('entry-a')));
      await tester.pumpAndSettle();

      expect(find.text('recipe r-a'), findsOneWidget);
      await unmountAll(tester);
    });

    testWidgets('removing a meal drops it at once and queues the removal', (tester) async {
      await open(tester, '/plans/p1');

      await tester.tap(find.byKey(const Key('entry-menu-b')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('remove-b')));
      await tester.pumpAndSettle();

      expect(find.text('Pancakes'), findsNothing);
      expect((await outbox.all()).single.type, MealPlanCommandType.removeEntry);
      expect(scheduler.edits, 1);
      await unmountAll(tester);
    });

    testWidgets('swapping asks which meal, exchanges the slots and queues one swap', (tester) async {
      await open(tester, '/plans/p1');

      await tester.tap(find.byKey(const Key('entry-menu-a')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('swap-a')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('option-b')));
      await tester.pumpAndSettle();

      final entries = {for (final e in (await repo.watchDetail('p1').first)!.entries) e.id: e};
      expect((entries['a']!.plannedDate, entries['a']!.mealType), ('2026-12-08', 1));
      expect((entries['b']!.plannedDate, entries['b']!.mealType), ('2026-12-07', 3));
      expect((await outbox.all()).single.type, MealPlanCommandType.swapEntries);
      await unmountAll(tester);
    });

    testWidgets('deleting the plan asks first, then returns to the plans with the delete queued', (tester) async {
      await open(tester, '/plans/p1');

      await tester.tap(find.byKey(const Key('delete-plan')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(await outbox.all(), isEmpty);

      await tester.tap(find.byKey(const Key('delete-plan')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm-delete-plan')));
      await tester.pumpAndSettle();

      expect((await outbox.all()).single.type, MealPlanCommandType.deletePlan);
      expect(find.text('No meal plans yet'), findsOneWidget);
      await unmountAll(tester);
    });

    testWidgets('a plan that is gone shows the not-found line', (tester) async {
      await open(tester, '/plans/nope');

      expect(find.text('This plan is no longer available.'), findsOneWidget);
      await unmountAll(tester);
    });
  });
}

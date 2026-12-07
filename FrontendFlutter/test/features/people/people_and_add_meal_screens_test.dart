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
import 'package:recipes_flutter/features/people/api/reference_dto.dart';
import 'package:recipes_flutter/features/people/data/reference_repository.dart';
import 'package:recipes_flutter/features/people/screens/people_screen.dart';
import 'package:recipes_flutter/features/recipes/data/recipes_repository.dart';
import 'package:recipes_flutter/features/recipes/providers/recipe_edit_providers.dart';
import 'package:recipes_flutter/features/recipes/providers/recipes_providers.dart';

import '../../support/edit_harness.dart';
import '../../support/recipe_fixtures.dart';

ReferenceData snapshot() => ReferenceData(
      serverTime: DateTime.utc(2026, 12, 7),
      households: const [ReferenceHouseholdDto(id: 'h1', name: 'The Stefanovs', personIds: ['elena', 'milo'])],
      persons: const [
        ReferencePersonDto(id: 'elena', name: 'Elena', dietaryPreferences: [1], healthConcerns: [2], notes: 'no nuts', dateOfBirth: '1990-04-01'),
        ReferencePersonDto(id: 'milo', name: 'Milo', dietaryPreferences: [], healthConcerns: []),
      ],
      products: const [],
    );

void main() {
  late AppDatabase db;
  late MealPlanOutbox outbox;
  late MealPlanRepository plans;
  late ReferenceRepository reference;
  late RecipesRepository recipes;
  late NoopEditScheduler scheduler;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    outbox = MealPlanOutbox(db);
    plans = MealPlanRepository(db, outbox);
    reference = ReferenceRepository(db);
    recipes = RecipesRepository(db);
    scheduler = NoopEditScheduler();
    await reference.replaceAll(snapshot());
    await recipes.applyPull(upserts: [recipeDto(id: 'r1', name: 'Lentil stew'), recipeDto(id: 'r2', name: 'Pancakes')], removeIds: {});
    await plans.applyPull(upserts: [
      MealPlanDto(
        id: 'p1',
        name: 'Week',
        householdId: 'h1',
        updatedAt: DateTime.utc(2026, 12, 7),
        entries: const [
          MealPlanEntryDto(id: 'e0', recipeId: 'r2', recipeName: 'Pancakes', plannedDate: '2026-12-08', mealType: 1, scope: 1, people: ['Elena'], personIds: ['elena']),
        ],
      ),
    ], removeIds: {});
  });
  tearDown(() => db.close().timeout(const Duration(seconds: 2), onTimeout: () {}));

  List<Override> overrides() => [
        mealPlanRepositoryProvider.overrideWithValue(plans),
        mealPlanOutboxProvider.overrideWithValue(outbox),
        referenceRepositoryProvider.overrideWithValue(reference),
        recipesRepositoryProvider.overrideWithValue(recipes),
        editSyncSchedulerProvider.overrideWithValue(scheduler),
        syncControllerProvider.overrideWith(FakeSyncController.new),
        outboxCountsProvider.overrideWith((ref) => Stream.value(const OutboxCounts(pending: 0, parked: 0))),
      ];

  final routes = [
    GoRoute(path: '/settings', builder: (_, _) => const Scaffold(body: Text('settings page'))),
    GoRoute(path: '/people', builder: (_, _) => const PeopleScreen()),
    GoRoute(path: '/plans', builder: (_, _) => const Scaffold(body: Text('plans page'))),
    GoRoute(
      path: '/plans/:id',
      builder: (_, s) => MealPlanScreen(planId: s.pathParameters['id']!, clock: () => DateTime(2026, 12, 8)),
    ),
  ];

  Future<void> open(WidgetTester tester, String location, {String locale = 'en'}) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpRouted(tester, routes, location, overrides(), locale: locale);
  }

  group('people screen', () {
    testWidgets('lists households with their people and what is known about them', (tester) async {
      await open(tester, '/people');

      expect(find.byKey(const Key('household-h1')), findsOneWidget);
      expect(find.text('Elena'), findsOneWidget);
      expect(find.text('Vegetarian · High blood pressure'), findsOneWidget);
      await unmountAll(tester);
    });

    testWidgets('tapping a person shows the details', (tester) async {
      await open(tester, '/people');

      await tester.tap(find.byKey(const Key('person-elena')));
      await tester.pumpAndSettle();

      expect(find.text('Diet: Vegetarian'), findsOneWidget);
      expect(find.text('Health: High blood pressure'), findsOneWidget);
      expect(find.text('Notes: no nuts'), findsOneWidget);
      expect(find.textContaining('Born:'), findsOneWidget);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('person-milo')));
      await tester.pumpAndSettle();
      expect(find.text('No details.'), findsOneWidget);
      await unmountAll(tester);
    });

    testWidgets('with nothing synced yet it says where the data comes from; Bulgarian works', (tester) async {
      await reference.replaceAll(ReferenceData(serverTime: DateTime.utc(2026), households: const [], persons: const [], products: const []));
      await open(tester, '/people', locale: 'bg');

      expect(find.text('Още няма домакинства'), findsOneWidget);
      await unmountAll(tester);
    });
  });

  group('add a meal', () {
    Future<void> chooseRecipe(WidgetTester tester, String name) async {
      await tester.tap(find.byKey(const Key('meal-recipe')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(name).last);
      await tester.pumpAndSettle();
    }

    testWidgets('picks a recipe, defaults to everyone, queues the meal and shows it', (tester) async {
      await open(tester, '/plans/p1');

      await tester.tap(find.byKey(const Key('add-meal-fab')));
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(find.byKey(const Key('meal-save'))).onPressed, isNull, reason: 'a recipe is required');
      await chooseRecipe(tester, 'Lentil stew');
      await tester.tap(find.byKey(const Key('meal-save')));
      await tester.pumpAndSettle();

      expect(find.text('Lentil stew'), findsOneWidget);
      final queued = (await outbox.all()).single;
      expect(queued.type, MealPlanCommandType.addEntry);
      expect(queued.payload['recipeId'], 'r1');
      expect(queued.payload['plannedDate'], '2026-12-08', reason: 'defaults to today');
      expect(queued.payload['personIds'], ['elena', 'milo']);
      expect(scheduler.edits, 1);
      await unmountAll(tester);
    });

    testWidgets('unticking people narrows who eats it; with nobody left it cannot be saved', (tester) async {
      await open(tester, '/plans/p1');
      await tester.tap(find.byKey(const Key('add-meal-fab')));
      await tester.pumpAndSettle();
      await chooseRecipe(tester, 'Lentil stew');

      await tester.tap(find.byKey(const Key('meal-person-elena')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('meal-person-milo')));
      await tester.pump();
      expect(tester.widget<FilledButton>(find.byKey(const Key('meal-save'))).onPressed, isNull);

      await tester.tap(find.byKey(const Key('meal-person-milo')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('meal-save')));
      await tester.pumpAndSettle();

      expect((await outbox.all()).single.payload['personIds'], ['milo']);
      await unmountAll(tester);
    });

    testWidgets('a clash with someone\'s existing meal is refused with one plain line and queues nothing', (tester) async {
      await open(tester, '/plans/p1');
      await tester.tap(find.byKey(const Key('add-meal-fab')));
      await tester.pumpAndSettle();
      await chooseRecipe(tester, 'Lentil stew');
      // Breakfast on the 8th already has Elena: pick breakfast too.
      await tester.tap(find.byKey(const Key('meal-type')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Breakfast').last);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('meal-save')));
      await tester.pumpAndSettle();

      expect(find.text('Someone already has a meal at that time.'), findsOneWidget);
      expect(await outbox.all(), isEmpty);
      await unmountAll(tester);
    });

    testWidgets('with no people known for the household it says so instead of opening the dialog', (tester) async {
      await reference.replaceAll(ReferenceData(serverTime: DateTime.utc(2026), households: const [], persons: const [], products: const []));
      await open(tester, '/plans/p1');

      await tester.tap(find.byKey(const Key('add-meal-fab')));
      await tester.pumpAndSettle();

      expect(find.textContaining('No people are known'), findsOneWidget);
      expect(find.byKey(const Key('meal-save')), findsNothing);
      await unmountAll(tester);
    });
  });
}

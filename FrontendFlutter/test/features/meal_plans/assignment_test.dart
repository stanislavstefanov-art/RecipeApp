import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:recipes_flutter/core/api/api_client.dart';
import 'package:recipes_flutter/core/api/api_exceptions.dart';
import 'package:recipes_flutter/core/db/app_database.dart';
import 'package:recipes_flutter/core/sync/outbox/outbox_command.dart';
import 'package:recipes_flutter/core/sync/sync_providers.dart';
import 'package:recipes_flutter/features/meal_plans/api/meal_plan_dto.dart';
import 'package:recipes_flutter/features/meal_plans/data/meal_plan_outbox.dart';
import 'package:recipes_flutter/features/meal_plans/data/meal_plan_repository.dart';
import 'package:recipes_flutter/features/meal_plans/screens/meal_plan_screen.dart';
import 'package:recipes_flutter/features/people/data/reference_repository.dart';
import 'package:recipes_flutter/features/recipes/data/recipes_repository.dart';
import 'package:recipes_flutter/features/recipes/providers/recipe_edit_providers.dart';
import 'package:recipes_flutter/features/recipes/providers/recipes_providers.dart';

import '../../support/edit_harness.dart';
import '../../support/recipe_fixtures.dart';

class _MockClient extends Mock implements ApiClient {}

class _Sender implements MealPlanSender {
  Object? failure;

  @override
  Future<void> send(MealPlanCommand command) async {
    if (failure != null) throw failure!;
  }
}

MealPlanDto plan() => MealPlanDto(
      id: 'p1',
      name: 'Week',
      householdId: 'h1',
      updatedAt: DateTime.utc(2026, 12, 7),
      entries: const [
        MealPlanEntryDto(
          id: 'e1',
          recipeId: 'r1',
          recipeName: 'Lentil stew',
          plannedDate: '2026-12-08',
          mealType: 3,
          scope: 1,
          people: ['Elena', 'Milo'],
          personIds: ['elena', 'milo'],
          assignments: [
            MealPlanAssignment(
                personId: 'elena',
                personName: 'Elena',
                assignedRecipeId: 'r1',
                assignedRecipeName: 'Lentil stew',
                recipeVariationId: 'v1',
                portionMultiplier: 1.5),
            MealPlanAssignment(personId: 'milo', personName: 'Milo', assignedRecipeId: 'r1', assignedRecipeName: 'Lentil stew'),
          ],
        ),
      ],
    );

void main() {
  late AppDatabase db;
  late MealPlanOutbox outbox;
  late MealPlanRepository repo;
  late RecipesRepository recipes;
  late NoopEditScheduler scheduler;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    outbox = MealPlanOutbox(db);
    repo = MealPlanRepository(db, outbox);
    recipes = RecipesRepository(db);
    scheduler = NoopEditScheduler();
    await recipes.applyPull(upserts: [recipeDto(id: 'r1', name: 'Lentil stew'), recipeDto(id: 'r2', name: 'Pancakes')], removeIds: {});
    await repo.applyPull(upserts: [plan()], removeIds: {});
  });
  tearDown(() => db.close().timeout(const Duration(seconds: 2), onTimeout: () {}));

  Future<MealPlanAssignment> of(String personId) async {
    final e = (await repo.watchDetail('p1').first)!.entries.single;
    return MealPlanRepository.assignmentsOf(e).firstWhere((a) => a.personId == personId);
  }

  group('data', () {
    test('a pull keeps what each person eats', () async {
      final elena = await of('elena');

      expect((elena.assignedRecipeName, elena.portionMultiplier, elena.recipeVariationId), ('Lentil stew', 1.5, 'v1'));
    });

    test('a portion change applies at once for that person only, keeps the variation and queues one command', () async {
      await repo.updateAssignment('p1', 'e1', 'elena',
          assignedRecipeId: 'r1', assignedRecipeName: 'Lentil stew', portionMultiplier: 2, notes: ' less salt ');

      final elena = await of('elena');
      expect((elena.portionMultiplier, elena.notes, elena.recipeVariationId), (2.0, 'less salt', 'v1'));
      expect((await of('milo')).portionMultiplier, 1);
      final queued = (await outbox.all()).single;
      expect(queued.type, MealPlanCommandType.updateAssignment);
      expect(queued.payload['portionMultiplier'], 2.0);
    });

    test('another recipe drops the old recipes variation', () async {
      await repo.updateAssignment('p1', 'e1', 'elena', assignedRecipeId: 'r2', assignedRecipeName: 'Pancakes', portionMultiplier: 1);

      final elena = await of('elena');
      expect((elena.assignedRecipeName, elena.recipeVariationId), ('Pancakes', null));
      expect((await outbox.all()).single.payload['recipeVariationId'], isNull);
    });

    test('an unknown person or meal changes and queues nothing', () async {
      await repo.updateAssignment('p1', 'e1', 'nobody', assignedRecipeId: 'r1', assignedRecipeName: 'x', portionMultiplier: 2);
      await repo.updateAssignment('p1', 'zzz', 'elena', assignedRecipeId: 'r1', assignedRecipeName: 'x', portionMultiplier: 2);

      expect(await outbox.all(), isEmpty);
    });

    test('a meal added on the phone starts with everyone eating the meal recipe at one portion', () async {
      await repo.addEntry(
          planId: 'p1',
          recipeId: 'r2',
          recipeName: 'Pancakes',
          plannedDate: '2026-12-09',
          mealType: 1,
          personIds: const ['elena'],
          personNames: const ['Elena']);

      final added = (await repo.watchDetail('p1').first)!.entries.firstWhere((e) => e.recipeId == 'r2');
      final a = MealPlanRepository.assignmentsOf(added).single;
      expect((a.personId, a.assignedRecipeId, a.portionMultiplier), ('elena', 'r2', 1.0));
    });

    test('the sender PUTs the whole assignment', () async {
      final client = _MockClient();
      when(() => client.putJson(any(), any())).thenAnswer((_) async => null);
      await repo.updateAssignment('p1', 'e1', 'elena', assignedRecipeId: 'r1', assignedRecipeName: 'Lentil stew', portionMultiplier: 2);

      await HttpMealPlanSender(client).send((await outbox.all()).single);

      verify(() => client.putJson('/api/meal-plans/p1/entries/e1/assignments', {
            'personId': 'elena',
            'assignedRecipeId': 'r1',
            'recipeVariationId': 'v1',
            'portionMultiplier': 2.0,
            'notes': null,
          })).called(1);
    });

    test('a 404 (the meal is gone) counts as done', () async {
      await repo.updateAssignment('p1', 'e1', 'elena', assignedRecipeId: 'r1', assignedRecipeName: 'x', portionMultiplier: 2);
      final sender = _Sender()..failure = const ApiProblemException(statusCode: 404);

      final result = await MealPlanPusher(outbox, sender).push();

      expect(result.rejected, 0);
      expect(await outbox.all(), isEmpty);
    });
  });

  group('screen', () {
    final routes = [
      GoRoute(path: '/plans', builder: (_, _) => const Scaffold(body: Text('plans page'))),
      GoRoute(
          path: '/plans/:id',
          builder: (_, s) => MealPlanScreen(planId: s.pathParameters['id']!, clock: () => DateTime(2026, 12, 8))),
    ];

    Future<void> open(WidgetTester tester) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pumpRouted(tester, routes, '/plans/p1', <Override>[
        mealPlanRepositoryProvider.overrideWithValue(repo),
        mealPlanOutboxProvider.overrideWithValue(outbox),
        recipesRepositoryProvider.overrideWithValue(recipes),
        referenceRepositoryProvider.overrideWithValue(ReferenceRepository(db)),
        editSyncSchedulerProvider.overrideWithValue(scheduler),
        syncControllerProvider.overrideWith(FakeSyncController.new),
        outboxCountsProvider.overrideWith((ref) => Stream.value(const OutboxCounts(pending: 0, parked: 0))),
      ]);
    }

    Future<void> openPeople(WidgetTester tester, String who) async {
      await tester.tap(find.byKey(const Key('entry-menu-e1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('people-e1')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(who));
      await tester.pumpAndSettle();
    }

    testWidgets('the menu asks whose meal, then edits that persons portion and notes', (tester) async {
      await open(tester);

      await openPeople(tester, 'Milo');
      await tester.enterText(find.byKey(const Key('assignment-portion')), '0,5');
      await tester.enterText(find.byKey(const Key('assignment-notes')), 'no onion');
      await tester.pump();
      await tester.tap(find.byKey(const Key('dialog-save')));
      await tester.pumpAndSettle();

      final milo = await of('milo');
      expect((milo.portionMultiplier, milo.notes), (0.5, 'no onion'));
      expect((await of('elena')).portionMultiplier, 1.5);
      expect(scheduler.edits, 1);
      await unmountAll(tester);
    });

    testWidgets('a portion of zero cannot be saved', (tester) async {
      await open(tester);
      await openPeople(tester, 'Elena');

      await tester.enterText(find.byKey(const Key('assignment-portion')), '0');
      await tester.pump();

      expect(tester.widget<FilledButton>(find.byKey(const Key('dialog-save'))).onPressed, isNull);
      await unmountAll(tester);
    });
  });
}

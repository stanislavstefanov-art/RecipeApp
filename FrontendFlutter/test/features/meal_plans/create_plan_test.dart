import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:recipes_flutter/core/api/api_client.dart';
import 'package:recipes_flutter/core/db/app_database.dart';
import 'package:recipes_flutter/core/sync/outbox/outbox_command.dart';
import 'package:recipes_flutter/core/sync/sync_providers.dart';
import 'package:recipes_flutter/features/meal_plans/api/meal_plan_sync_api.dart';
import 'package:recipes_flutter/features/meal_plans/data/meal_plan_outbox.dart';
import 'package:recipes_flutter/features/meal_plans/data/meal_plan_repository.dart';
import 'package:recipes_flutter/features/meal_plans/data/meal_plan_sync_resource.dart';
import 'package:recipes_flutter/features/meal_plans/screens/meal_plans_screen.dart';
import 'package:recipes_flutter/features/people/api/reference_dto.dart';
import 'package:recipes_flutter/features/people/data/reference_repository.dart';
import 'package:recipes_flutter/features/recipes/providers/recipe_edit_providers.dart';

import '../../support/edit_harness.dart';

class _MockClient extends Mock implements ApiClient {}

void main() {
  late AppDatabase db;
  late MealPlanOutbox outbox;
  late MealPlanRepository repo;
  late ReferenceRepository reference;
  late NoopEditScheduler scheduler;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    outbox = MealPlanOutbox(db);
    repo = MealPlanRepository(db, outbox);
    reference = ReferenceRepository(db);
    scheduler = NoopEditScheduler();
    await reference.replaceAll(ReferenceData(
      serverTime: DateTime.utc(2026, 12, 7),
      households: const [ReferenceHouseholdDto(id: 'h1', name: 'Home', personIds: [])],
      persons: const [],
      products: const [],
    ));
  });
  tearDown(() => db.close().timeout(const Duration(seconds: 2), onTimeout: () {}));

  group('data', () {
    test('a created plan exists at once, empty, and queues one create with its own id', () async {
      final id = await repo.createPlan(name: '  Week 50 ', householdId: 'h1');

      final detail = (await repo.watchDetail(id).first)!;
      expect(detail.plan.name, 'Week 50');
      expect(detail.plan.householdId, 'h1');
      expect(detail.entries, isEmpty);
      final queued = (await outbox.all()).single;
      expect(queued.type, MealPlanCommandType.createPlan);
      expect(queued.planId, id);
      expect(queued.payload, {'name': 'Week 50', 'householdId': 'h1'});
      expect(await outbox.planIdsCreatedOffline(), {id});
    });

    test('the sender posts the plan with its client id and an idempotency key', () async {
      final client = _MockClient();
      when(() => client.postJson(any(), any(), headers: any(named: 'headers'))).thenAnswer((_) async => null);
      final id = await repo.createPlan(name: 'Week', householdId: 'h1');
      final command = (await outbox.all()).single;

      await HttpMealPlanSender(client).send(command);

      final captured = verify(() => client.postJson('/api/meal-plans', captureAny(), headers: captureAny(named: 'headers'))).captured;
      expect(captured[0], {'id': id, 'name': 'Week', 'householdId': 'h1'});
      expect(captured[1], {'Idempotency-Key': command.idempotencyKey});
    });

    test('a plan not yet sent is not offered as deleted on the server, and a pull does not remove it', () async {
      final id = await repo.createPlan(name: 'Week', householdId: 'h1');
      final resource = MealPlanSyncResource(MealPlanSyncApi(_MockClient()), repo, outbox);

      expect(await resource.localIds(), isNot(contains(id)));
      await resource.commit(batches: const [], removeIds: {id});

      expect(await repo.watchDetail(id).first, isNotNull);
    });

    test('adding a meal to a plan created offline queues after the create, in order', () async {
      final id = await repo.createPlan(name: 'Week', householdId: 'h1');
      await repo.addEntry(
        planId: id,
        recipeId: 'r1',
        recipeName: 'Stew',
        plannedDate: '2026-12-09',
        mealType: 3,
        personIds: const ['elena'],
        personNames: const ['Elena'],
      );

      expect((await outbox.pending()).map((c) => c.type), [MealPlanCommandType.createPlan, MealPlanCommandType.addEntry]);
    });

    test('deleting a plan that was never sent drops its queued create, leaving one delete the server treats as done', () async {
      final id = await repo.createPlan(name: 'Week', householdId: 'h1');

      await repo.deletePlan(id);

      expect((await outbox.all()).map((c) => c.type), [MealPlanCommandType.deletePlan]);
      expect(await repo.watchDetail(id).first, isNull);
    });
  });

  group('screen', () {
    final routes = [
      GoRoute(path: '/recipes', builder: (_, _) => const Scaffold(body: Text('recipes page'))),
      GoRoute(path: '/plans', builder: (_, _) => const MealPlansScreen()),
      GoRoute(path: '/plans/:id', builder: (_, s) => Scaffold(body: Text('plan ${s.pathParameters['id']}'))),
    ];

    Future<void> open(WidgetTester tester) => pumpRouted(tester, routes, '/plans', <Override>[
          mealPlanRepositoryProvider.overrideWithValue(repo),
          mealPlanOutboxProvider.overrideWithValue(outbox),
          referenceRepositoryProvider.overrideWithValue(reference),
          editSyncSchedulerProvider.overrideWithValue(scheduler),
          syncControllerProvider.overrideWith(FakeSyncController.new),
          outboxCountsProvider.overrideWith((ref) => Stream.value(const OutboxCounts(pending: 0, parked: 0))),
        ]);

    testWidgets('the + button asks for a name, creates the plan offline and opens it', (tester) async {
      await open(tester);

      await tester.tap(find.byKey(const Key('plans-fab')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('new-plan-fab')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('dialog-text')), 'Christmas week');
      await tester.tap(find.byKey(const Key('dialog-save')));
      await tester.pumpAndSettle();

      final queued = (await outbox.all()).single;
      expect(queued.type, MealPlanCommandType.createPlan);
      expect(find.text('plan ${queued.planId}'), findsOneWidget);
      expect(scheduler.edits, 1);
      await unmountAll(tester);
    });

    testWidgets('with no household known yet it asks to sync instead of asking for a name', (tester) async {
      await reference.replaceAll(ReferenceData(serverTime: DateTime.utc(2026), households: const [], persons: const [], products: const []));
      await open(tester);

      await tester.tap(find.byKey(const Key('plans-fab')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('new-plan-fab')));
      await tester.pumpAndSettle();

      expect(find.textContaining('Sync once'), findsOneWidget);
      expect(find.byKey(const Key('dialog-text')), findsNothing);
      await unmountAll(tester);
    });
  });
}

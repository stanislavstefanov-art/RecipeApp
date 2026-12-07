import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipes_flutter/core/api/api_client.dart';
import 'package:recipes_flutter/core/api/api_exceptions.dart';
import 'package:recipes_flutter/core/db/app_database.dart';
import 'package:recipes_flutter/core/sync/sync_ports.dart';
import 'package:recipes_flutter/features/meal_plans/api/meal_plan_dto.dart';
import 'package:recipes_flutter/features/meal_plans/api/meal_plan_sync_api.dart';
import 'package:recipes_flutter/features/meal_plans/data/meal_plan_outbox.dart';
import 'package:recipes_flutter/features/meal_plans/data/meal_plan_repository.dart';
import 'package:recipes_flutter/features/meal_plans/data/meal_plan_sync_resource.dart';
import 'package:recipes_flutter/features/recipes/data/recipes_repository.dart';

class _NoApi extends MealPlanSyncApi {
  _NoApi() : super(ApiClient(baseUrl: 'http://unused', tokenProvider: () async => null));
}

class FakeSender implements MealPlanSender {
  final List<int> sentIds = [];
  final Map<int, Object> failures = {};

  @override
  Future<void> send(MealPlanCommand command) async {
    sentIds.add(command.id);
    final failure = failures[command.id];
    if (failure != null) throw failure;
  }
}

MealPlanEntryDto meal(String id, String date, int type, {String recipe = 'Soup', List<String> people = const []}) =>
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

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    outbox = MealPlanOutbox(db);
    repo = MealPlanRepository(db, outbox);
  });
  tearDown(() => db.close());

  Future<MealPlanDetail?> detail([String id = 'p1']) => repo.watchDetail(id).first;

  group('repository', () {
    test('a pulled plan shows its meals by date then meal type, with who eats', () async {
      await repo.applyPull(upserts: [
        plan(entries: [
          meal('c', '2026-12-08', 3),
          meal('a', '2026-12-07', 3, people: ['Elena', 'Milo']),
          meal('b', '2026-12-07', 1),
        ]),
      ], removeIds: {});

      final d = (await detail())!;

      expect(d.entries.map((e) => e.id), ['b', 'a', 'c']);
      expect(d.entries[1].people, 'Elena, Milo');
    });

    test('the summary has the count and the date range', () async {
      await repo.applyPull(upserts: [
        plan(entries: [meal('a', '2026-12-09', 3), meal('b', '2026-12-07', 2)]),
        plan(id: 'empty', name: 'Empty'),
      ], removeIds: {});

      final summaries = {for (final s in await repo.watchPlans().first) s.plan.id: s};

      expect(summaries['p1']!.entryCount, 2);
      expect(summaries['p1']!.firstDate, '2026-12-07');
      expect(summaries['p1']!.lastDate, '2026-12-09');
      expect(summaries['empty']!.firstDate, isNull);
    });

    test('removeEntry removes the meal at once and queues the removal', () async {
      await repo.applyPull(upserts: [plan(entries: [meal('a', '2026-12-07', 3)])], removeIds: {});

      await repo.removeEntry('p1', 'a');

      expect((await detail())!.entries, isEmpty);
      final queued = (await outbox.all()).single;
      expect(queued.type, MealPlanCommandType.removeEntry);
      expect(queued.payload, {'entryId': 'a'});
    });

    test('removing a meal that is not there queues nothing', () async {
      await repo.applyPull(upserts: [plan()], removeIds: {});

      await repo.removeEntry('p1', 'nope');

      expect(await outbox.all(), isEmpty);
    });

    test('swapEntries exchanges date and meal type, like the server, and queues one swap', () async {
      await repo.applyPull(upserts: [
        plan(entries: [meal('a', '2026-12-07', 3, recipe: 'Soup'), meal('b', '2026-12-09', 2, recipe: 'Salad')]),
      ], removeIds: {});

      await repo.swapEntries('p1', 'a', 'b');

      final byId = {for (final e in (await detail())!.entries) e.id: e};
      expect((byId['a']!.plannedDate, byId['a']!.mealType), ('2026-12-09', 2));
      expect((byId['b']!.plannedDate, byId['b']!.mealType), ('2026-12-07', 3));
      final queued = (await outbox.all()).single;
      expect(queued.type, MealPlanCommandType.swapEntries);
      expect(queued.payload, {'entryAId': 'a', 'entryBId': 'b'});
    });

    test('swapping with itself or with a missing meal does nothing', () async {
      await repo.applyPull(upserts: [plan(entries: [meal('a', '2026-12-07', 3)])], removeIds: {});

      await repo.swapEntries('p1', 'a', 'a');
      await repo.swapEntries('p1', 'a', 'ghost');

      expect(await outbox.all(), isEmpty);
    });

    test('deletePlan removes it and its queued edits, then queues exactly one delete', () async {
      await repo.applyPull(upserts: [plan(entries: [meal('a', '2026-12-07', 3), meal('b', '2026-12-08', 3)])], removeIds: {});
      await repo.removeEntry('p1', 'a');

      await repo.deletePlan('p1');

      expect(await detail(), isNull);
      expect(await db.select(db.mealPlanEntries).get(), isEmpty);
      expect((await outbox.all()).map((c) => c.type), [MealPlanCommandType.deletePlan]);
    });

    test('dismissing a refused command clears it', () async {
      await repo.applyPull(upserts: [plan(entries: [meal('a', '2026-12-07', 3), meal('b', '2026-12-08', 3)])], removeIds: {});
      await repo.swapEntries('p1', 'a', 'b');
      await outbox.reject((await outbox.all()).single.id, 'gone');

      await repo.dismiss((await outbox.all()).single);

      expect(await outbox.all(), isEmpty);
    });

    test('a pull replaces a plan\'s meals and removes plans gone from the server', () async {
      await repo.applyPull(upserts: [plan(entries: [meal('a', '2026-12-07', 3)]), plan(id: 'p2', name: 'Other')], removeIds: {});

      await repo.applyPull(upserts: [plan(name: 'Week 1b', entries: [meal('z', '2026-12-10', 3)])], removeIds: {'p2'});

      expect(await repo.allIds(), {'p1'});
      final d = (await detail())!;
      expect(d.plan.name, 'Week 1b');
      expect(d.entries.map((e) => e.id), ['z']);
    });

    test('the plan stream refreshes on a meal-only change, even with the recipe streams alive', () async {
      await repo.applyPull(upserts: [plan(entries: [meal('a', '2026-12-07', 3)])], removeIds: {});
      final recipes = RecipesRepository(db);
      final recipeSub = recipes.watchAll().listen((_) {});
      final counts = <int>[];
      final sub = repo.watchPlans().listen((l) => counts.add(l.single.entryCount));
      await Future<void>.delayed(const Duration(milliseconds: 60));

      await repo.removeEntry('p1', 'a');
      await Future<void>.delayed(const Duration(milliseconds: 60));

      expect(counts.first, 1);
      expect(counts.last, 0);
      await sub.cancel();
      await recipeSub.cancel();
    });
  });

  group('pusher', () {
    late FakeSender sender;
    late MealPlanPusher pusher;

    setUp(() {
      sender = FakeSender();
      pusher = MealPlanPusher(outbox, sender);
    });

    Future<int> queue(String planId, MealPlanCommandType type) async {
      await outbox.enqueue(type: type, planId: planId, payload: const {});
      return (await outbox.all()).last.id;
    }

    test('accepted commands are removed in order', () async {
      final a = await queue('p1', MealPlanCommandType.removeEntry);
      final b = await queue('p1', MealPlanCommandType.swapEntries);

      final result = await pusher.push();

      expect(sender.sentIds, [a, b]);
      expect(result.sent, 2);
      expect(await outbox.all(), isEmpty);
    });

    test('a 404 on a removal or a plan delete means it is already gone', () async {
      final remove = await queue('p1', MealPlanCommandType.removeEntry);
      final delete = await queue('p2', MealPlanCommandType.deletePlan);
      sender.failures
        ..[remove] = const ApiProblemException(statusCode: 404)
        ..[delete] = const ApiProblemException(statusCode: 404);

      final result = await pusher.push();

      expect(result.rejected, 0);
      expect(await outbox.all(), isEmpty);
    });

    test('a swap whose meals are gone is parked with the reason and blocks only that plan', () async {
      final swap = await queue('p1', MealPlanCommandType.swapEntries);
      await queue('p1', MealPlanCommandType.removeEntry);
      final other = await queue('p2', MealPlanCommandType.removeEntry);
      sender.failures[swap] = const ApiProblemException(statusCode: 404, detail: 'Meal plan entry was not found.');

      final result = await pusher.push();

      expect(result.rejected, 1);
      expect(sender.sentIds, [swap, other]);
      final remaining = await outbox.all();
      expect(remaining.first.status, MealPlanCommandStatus.rejected);
      expect(remaining.first.errorMessage, 'Meal plan entry was not found.');
      expect(remaining, hasLength(2));
    });

    test('offline and server errors leave the command queued and are rethrown', () async {
      final id = await queue('p1', MealPlanCommandType.removeEntry);
      sender.failures[id] = const NetworkException();
      await expectLater(pusher.push(), throwsA(isA<NetworkException>()));
      sender.failures[id] = const ApiProblemException(statusCode: 500);
      await expectLater(pusher.push(), throwsA(isA<ApiProblemException>()));

      expect((await outbox.pending()).single.id, id);
    });
  });

  group('sync resource', () {
    late MealPlanSyncResource resource;

    setUp(() => resource = MealPlanSyncResource(_NoApi(), repo, outbox));

    PullBatch batch(List<MealPlanDto> items) => PullBatch(
          serverTime: DateTime.utc(2026, 12, 7),
          itemIds: [for (final i in items) i.id],
          liveIds: [for (final i in items) i.id],
          payload: items,
        );

    test('a plan with queued edits (for instance a delete not sent yet) is not brought back or changed by a pull', () async {
      await repo.applyPull(upserts: [plan(entries: [meal('a', '2026-12-07', 3)])], removeIds: {});
      await repo.deletePlan('p1');

      await resource.commit(batches: [batch([plan(name: 'Server version')])], removeIds: {});

      expect(await repo.allIds(), isEmpty);
    });

    test('plans without queued edits are applied and removed as the server says', () async {
      await repo.applyPull(upserts: [plan(), plan(id: 'gone', name: 'Gone')], removeIds: {});

      await resource.commit(batches: [batch([plan(name: 'Renamed')])], removeIds: {'gone'});

      expect(await repo.allIds(), {'p1'});
      expect((await detail())!.plan.name, 'Renamed');
    });
  });
}

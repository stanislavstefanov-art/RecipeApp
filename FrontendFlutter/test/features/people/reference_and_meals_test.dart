import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:recipes_flutter/core/api/api_client.dart';
import 'package:recipes_flutter/core/db/app_database.dart';
import 'package:recipes_flutter/features/meal_plans/api/meal_plan_dto.dart';
import 'package:recipes_flutter/features/meal_plans/data/meal_plan_outbox.dart';
import 'package:recipes_flutter/features/meal_plans/data/meal_plan_repository.dart';
import 'package:recipes_flutter/features/people/api/reference_dto.dart';
import 'package:recipes_flutter/features/people/data/reference_repository.dart';

class _MockClient extends Mock implements ApiClient {}

ReferenceData snapshot({List<ReferencePersonDto>? persons, List<ReferenceHouseholdDto>? households}) => ReferenceData(
      serverTime: DateTime.utc(2026, 12, 7),
      households: households ??
          [
            const ReferenceHouseholdDto(id: 'h1', name: 'Home', personIds: ['elena', 'milo']),
            const ReferenceHouseholdDto(id: 'h2', name: 'Roommates', personIds: ['alex']),
          ],
      persons: persons ??
          [
            const ReferencePersonDto(id: 'elena', name: 'Elena', dietaryPreferences: [1, 4], healthConcerns: [2], notes: 'no nuts', dateOfBirth: '1990-04-01', gender: 2),
            const ReferencePersonDto(id: 'milo', name: 'milo', dietaryPreferences: [], healthConcerns: []),
            const ReferencePersonDto(id: 'alex', name: 'Alex', dietaryPreferences: [], healthConcerns: [3]),
          ],
      products: const [ReferenceProductDto(id: 'p1', name: 'Milk')],
    );

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  group('reference data', () {
    late ReferenceRepository repo;

    setUp(() => repo = ReferenceRepository(db));

    test('the snapshot gives households with their people, sorted, and the person profiles', () async {
      await repo.replaceAll(snapshot());

      final households = await repo.households();

      expect(households.map((h) => h.household.name), ['Home', 'Roommates']);
      expect(households.first.people.map((p) => p.name), ['Elena', 'milo']);
      final elena = households.first.people.first;
      expect(elena.dietaryPreferences, '1,4');
      expect(elena.healthConcerns, '2');
      expect(elena.notes, 'no nuts');
      expect(elena.dateOfBirth, '1990-04-01');
      expect(elena.gender, 2);
    });

    test('peopleOf is the people of one household, empty for an unknown or missing one', () async {
      await repo.replaceAll(snapshot());

      expect((await repo.peopleOf('h2')).map((p) => p.name), ['Alex']);
      expect(await repo.peopleOf('nope'), isEmpty);
      expect(await repo.peopleOf(null), isEmpty);
    });

    test('every sync replaces the copy: removed people and households disappear', () async {
      await repo.replaceAll(snapshot());

      await repo.replaceAll(snapshot(
        households: [const ReferenceHouseholdDto(id: 'h1', name: 'Home', personIds: ['elena'])],
        persons: [const ReferencePersonDto(id: 'elena', name: 'Elena', dietaryPreferences: [], healthConcerns: [])],
      ));

      expect(await repo.allIds(), {'h1', 'elena', 'p1'});
      expect((await repo.households()).single.people.map((p) => p.name), ['Elena']);
    });

    test('the snapshot lists every id as live, and the resource commits the first batch', () async {
      final data = snapshot();
      expect(data.allIds.toSet(), {'h1', 'h2', 'elena', 'milo', 'alex', 'p1'});

      final client = _MockClient();
      when(() => client.getJson('/api/reference-data')).thenAnswer((_) async => {
            'serverTime': '2026-12-07T12:00:00Z',
            'households': [
              {'id': 'h1', 'name': 'Home', 'personIds': ['elena']},
            ],
            'persons': [
              {'id': 'elena', 'name': 'Elena', 'dietaryPreferences': [1], 'healthConcerns': [], 'notes': null, 'dateOfBirth': null, 'gender': null},
            ],
            'products': [
              {'id': 'p1', 'name': 'Milk'},
            ],
          });
      final resource = ReferenceSyncResource(ReferenceApi(client), repo);

      final batch = await resource.fetchChanges(DateTime.utc(2026, 1, 1));
      await resource.commit(batches: [batch], removeIds: const {});

      expect(batch.liveIds.toSet(), {'h1', 'elena', 'p1'});
      expect((await repo.households()).single.people.single.dietaryPreferences, '1');
    });
  });

  group('adding a meal', () {
    late MealPlanOutbox outbox;
    late MealPlanRepository repo;

    setUp(() async {
      outbox = MealPlanOutbox(db);
      repo = MealPlanRepository(db, outbox);
      await repo.applyPull(upserts: [
        MealPlanDto(
          id: 'p1',
          name: 'Week',
          householdId: 'h1',
          updatedAt: DateTime.utc(2026, 12, 7),
          entries: [
            const MealPlanEntryDto(
              id: 'existing',
              recipeId: 'r0',
              recipeName: 'Soup',
              plannedDate: '2026-12-08',
              mealType: 3,
              scope: 1,
              people: ['Elena'],
              personIds: ['elena'],
            ),
          ],
        ),
      ], removeIds: {});
    });

    Future<bool> add({String date = '2026-12-09', int type = 3, List<String> ids = const ['elena', 'milo'], List<String> names = const ['Elena', 'Milo']}) =>
        repo.addEntry(
          planId: 'p1',
          recipeId: 'r1',
          recipeName: 'Stew',
          plannedDate: date,
          mealType: type,
          personIds: ids,
          personNames: names,
        );

    test('shows the meal at once with who eats it, and queues it with a client id', () async {
      expect(await add(), isTrue);

      final entry = (await repo.watchDetail('p1').first)!.entries.firstWhere((e) => e.recipeName == 'Stew');
      expect(entry.people, 'Elena, Milo');
      expect(entry.personIds, 'elena,milo');
      final queued = (await outbox.all()).single;
      expect(queued.type, MealPlanCommandType.addEntry);
      expect(queued.payload['entryId'], entry.id);
      expect(queued.payload['personIds'], ['elena', 'milo']);
      expect(queued.payload['plannedDate'], '2026-12-09');
    });

    test('a person who already has a meal in that slot refuses it, changing and queueing nothing', () async {
      expect(await add(date: '2026-12-08', ids: ['elena', 'milo']), isFalse);

      expect((await repo.watchDetail('p1').first)!.entries, hasLength(1));
      expect(await outbox.all(), isEmpty);
    });

    test('the same slot for other people, or another meal type, is fine', () async {
      expect(await add(date: '2026-12-08', ids: ['milo'], names: ['Milo']), isTrue);
      expect(await add(date: '2026-12-08', type: 2), isTrue);
    });

    test('a pulled meal keeps who eats it, so the next add can see the clash', () async {
      await repo.applyPull(upserts: [
        MealPlanDto(
          id: 'p1',
          name: 'Week',
          householdId: 'h1',
          updatedAt: DateTime.utc(2026, 12, 7),
          entries: [
            const MealPlanEntryDto(id: 'e', recipeId: 'r', recipeName: 'Soup', plannedDate: '2026-12-10', mealType: 3, scope: 1, people: ['Milo'], personIds: ['milo']),
          ],
        ),
      ], removeIds: {});

      expect(await add(date: '2026-12-10', ids: ['milo'], names: ['Milo']), isFalse);
    });

    test('the sender posts the meal with its client id, the recipe as each person\'s recipe, and an idempotency key', () async {
      final client = _MockClient();
      when(() => client.postJson(any(), any(), headers: any(named: 'headers'))).thenAnswer((_) async => null);
      await add(ids: ['elena'], names: ['Elena']);
      final command = (await outbox.all()).single;

      await HttpMealPlanSender(client).send(command);

      final captured = verify(() => client.postJson('/api/meal-plans/p1/entries', captureAny(), headers: captureAny(named: 'headers'))).captured;
      final body = captured[0] as Map<String, dynamic>;
      expect(body['id'], command.payload['entryId']);
      expect(body['recipeId'], 'r1');
      expect(body['mealType'], 3);
      expect(body['scope'], 1);
      expect(body['assignments'], [
        {'personId': 'elena', 'assignedRecipeId': 'r1', 'recipeVariationId': null, 'portionMultiplier': 1, 'notes': null},
      ]);
      expect(captured[1], {'Idempotency-Key': command.idempotencyKey});
    });
  });
}

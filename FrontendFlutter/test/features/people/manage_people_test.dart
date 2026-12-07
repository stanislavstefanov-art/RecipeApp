import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:recipes_flutter/core/api/api_client.dart';
import 'package:recipes_flutter/core/api/api_exceptions.dart';
import 'package:recipes_flutter/core/db/app_database.dart';
import 'package:recipes_flutter/core/sync/sync_engine.dart';
import 'package:recipes_flutter/core/sync/sync_providers.dart';
import 'package:recipes_flutter/features/people/api/people_api.dart';
import 'package:recipes_flutter/features/people/api/reference_dto.dart';
import 'package:recipes_flutter/features/people/data/reference_repository.dart';
import 'package:recipes_flutter/features/people/providers/people_providers.dart';
import 'package:recipes_flutter/features/people/screens/people_screen.dart';

import '../../support/edit_harness.dart';

class _MockClient extends Mock implements ApiClient {}

class _FakePeopleApi implements PeopleApi {
  final calls = <String>[];
  NewPerson? person;
  Object? failWith;

  Future<void> _do(String call) async {
    if (failWith != null) throw failWith!;
    calls.add(call);
  }

  @override
  Future<void> createHousehold(String name) => _do('createHousehold $name');

  @override
  Future<void> deleteHousehold(String householdId) => _do('deleteHousehold $householdId');

  @override
  Future<void> createPerson(NewPerson p) {
    person = p;
    return _do('createPerson ${p.name}');
  }

  @override
  Future<void> deletePerson(String personId) => _do('deletePerson $personId');

  @override
  Future<void> addMember(String householdId, String personId) => _do('addMember $householdId $personId');
}

void main() {
  group('api', () {
    test('each action goes to the server route the web app uses', () async {
      final client = _MockClient();
      when(() => client.postJson(any(), any())).thenAnswer((_) async => null);
      when(() => client.deleteJson(any())).thenAnswer((_) async => null);
      final api = HttpPeopleApi(client);

      await api.createHousehold('Home');
      await api.deleteHousehold('h1');
      await api.deletePerson('p1');
      await api.addMember('h1', 'p1');
      await api.createPerson(const NewPerson(
        name: 'Anna',
        householdId: 'h1',
        dateOfBirth: '1990-04-01',
        gender: 2,
        dietaryPreferences: [1],
        healthConcerns: [3],
        notes: 'no nuts',
      ));

      verify(() => client.postJson('/api/households', {'name': 'Home'})).called(1);
      verify(() => client.deleteJson('/api/households/h1')).called(1);
      verify(() => client.deleteJson('/api/persons/p1')).called(1);
      verify(() => client.postJson('/api/households/h1/members/p1', {})).called(1);
      verify(() => client.postJson('/api/persons', {
            'name': 'Anna',
            'householdId': 'h1',
            'dateOfBirth': '1990-04-01',
            'gender': 2,
            'dietaryPreferences': [1],
            'healthConcerns': [3],
            'notes': 'no nuts',
          })).called(1);
    });
  });

  group('screen', () {
    late AppDatabase db;
    late ReferenceRepository reference;
    late _FakePeopleApi api;
    late _CountingSync sync;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      reference = ReferenceRepository(db);
      api = _FakePeopleApi();
      await reference.replaceAll(ReferenceData(
        serverTime: DateTime.utc(2026, 12, 7),
        households: const [
          ReferenceHouseholdDto(id: 'h1', name: 'Home', personIds: ['elena']),
          ReferenceHouseholdDto(id: 'h2', name: 'Cabin', personIds: ['milo']),
        ],
        persons: const [
          ReferencePersonDto(id: 'elena', name: 'Elena', dietaryPreferences: [], healthConcerns: []),
          ReferencePersonDto(id: 'milo', name: 'Milo', dietaryPreferences: [], healthConcerns: []),
        ],
        products: const [],
      ));
    });
    tearDown(() => db.close().timeout(const Duration(seconds: 2), onTimeout: () {}));

    final routes = [
      GoRoute(path: '/settings', builder: (_, _) => const Scaffold(body: Text('settings page'))),
      GoRoute(path: '/people', builder: (_, _) => const PeopleScreen()),
    ];

    Future<void> open(WidgetTester tester) async {
      sync = _CountingSync();
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pumpRouted(tester, routes, '/people', <Override>[
        referenceRepositoryProvider.overrideWithValue(reference),
        peopleApiProvider.overrideWithValue(api),
        syncControllerProvider.overrideWith(() => sync),
      ]);
    }

    Future<void> menu(WidgetTester tester, String householdId, String item) async {
      await tester.tap(find.byKey(Key('household-menu-$householdId')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(item));
      await tester.pumpAndSettle();
    }

    testWidgets('the + button creates a household and then re-reads the server', (tester) async {
      await open(tester);

      await tester.tap(find.byKey(const Key('new-household-fab')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('dialog-text')), 'Grandma');
      await tester.tap(find.byKey(const Key('dialog-save')));
      await tester.pumpAndSettle();

      expect(api.calls, ['createHousehold Grandma']);
      expect(sync.syncs, 1);
      expect(find.text('Saved.'), findsOneWidget);
      await unmountAll(tester);
    });

    testWidgets('adding a person needs a name, a birth date and a gender, then sends the whole form', (tester) async {
      await open(tester);
      await menu(tester, 'h1', 'Add person');

      FilledButton save() => tester.widget<FilledButton>(find.byKey(const Key('dialog-save')));
      expect(save().onPressed, isNull);
      await tester.enterText(find.byKey(const Key('person-name')), 'Anna');
      await tester.tap(find.byKey(const Key('person-gender-2')));
      await tester.pump();
      expect(save().onPressed, isNull);
      await tester.tap(find.byKey(const Key('person-born')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('person-diet-1')));
      await tester.tap(find.byKey(const Key('person-health-3')));
      await tester.enterText(find.byKey(const Key('person-notes')), 'no nuts');
      await tester.pump();
      await tester.tap(find.byKey(const Key('dialog-save')));
      await tester.pumpAndSettle();

      final p = api.person!;
      expect((p.name, p.householdId, p.gender, p.notes), ('Anna', 'h1', 2, 'no nuts'));
      expect(p.dietaryPreferences, [1]);
      expect(p.healthConcerns, [3]);
      expect(p.dateOfBirth, matches(RegExp(r'^\d{4}-\d{2}-\d{2}$')));
      expect(sync.syncs, 1);
      await unmountAll(tester);
    });

    testWidgets('an existing person of another household can be added, and only people not already there are offered',
        (tester) async {
      await open(tester);
      await menu(tester, 'h1', 'Add someone from another household');

      expect(find.byKey(const Key('pick-person-elena')), findsNothing);
      await tester.tap(find.byKey(const Key('pick-person-milo')));
      await tester.pumpAndSettle();

      expect(api.calls, ['addMember h1 milo']);
      await unmountAll(tester);
    });

    testWidgets('deleting a household or a person asks first, and a No changes nothing', (tester) async {
      await open(tester);

      await menu(tester, 'h2', 'Delete household');
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(api.calls, isEmpty);

      await menu(tester, 'h2', 'Delete household');
      await tester.tap(find.byKey(const Key('confirm-delete-household')));
      await tester.pumpAndSettle();
      expect(api.calls, ['deleteHousehold h2']);

      await tester.tap(find.byKey(const Key('person-elena')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('delete-person-elena')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm-delete-person')));
      await tester.pumpAndSettle();
      expect(api.calls.last, 'deletePerson elena');
      await unmountAll(tester);
    });

    testWidgets('offline, one plain error line is shown and the app does not sync', (tester) async {
      api.failWith = const NetworkException();
      await open(tester);

      await tester.tap(find.byKey(const Key('new-household-fab')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('dialog-text')), 'Grandma');
      await tester.tap(find.byKey(const Key('dialog-save')));
      await tester.pumpAndSettle();

      expect(find.text('Cannot reach the server. Check your connection.'), findsOneWidget);
      expect(sync.syncs, 0);
      await unmountAll(tester);
    });
  });
}

class _CountingSync extends FakeSyncController {
  int syncs = 0;

  @override
  Future<SyncRunResult> sync({bool manual = false, bool afterEdit = false}) async {
    syncs++;
    return super.sync(manual: manual, afterEdit: afterEdit);
  }
}

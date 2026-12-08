import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:recipes_flutter/core/api/api_client.dart';
import 'package:recipes_flutter/core/auth/user_profile.dart';
import 'package:recipes_flutter/core/settings/settings_providers.dart';
import 'package:recipes_flutter/features/cooking_log/api/cooking_log_dto.dart';
import 'package:recipes_flutter/features/cooking_log/data/cooking_log_outbox.dart';
import 'package:recipes_flutter/features/cooking_log/data/cooking_log_repository.dart';
import 'package:recipes_flutter/features/people/api/reference_dto.dart';
import 'package:recipes_flutter/features/people/data/reference_repository.dart';
import 'package:recipes_flutter/features/recipes/screens/recipe_detail_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/edit_harness.dart';
import '../../support/recipe_fixtures.dart';

class _MockClient extends Mock implements ApiClient {}

void main() {
  late EditHarness h;

  setUp(() async {
    h = EditHarness.create();
    await h.repo.applyPull(upserts: [recipeDto(id: 'r1', name: 'Soup')], removeIds: {});
    await h.cookingLog.log(recipeId: 'r1', recipeName: 'Soup', cookedOn: DateTime(2026, 12, 1), servings: 2);
  });
  tearDown(() => h.dispose());

  Future<void> seedPeople() => ReferenceRepository(h.db).replaceAll(ReferenceData(
        serverTime: DateTime.utc(2026, 12, 7),
        households: const [ReferenceHouseholdDto(id: 'h1', name: 'Home', personIds: ['elena', 'milo'])],
        persons: const [
          ReferencePersonDto(id: 'milo', name: 'Milo', dietaryPreferences: [], healthConcerns: []),
          ReferencePersonDto(id: 'elena', name: 'Elena', dietaryPreferences: [], healthConcerns: []),
        ],
        products: const [],
      ));

  group('data', () {
    test('who cooked is kept on the entry and queued for the server, none sends null', () async {
      await h.cookingLogOutbox.deleteAllForEntry((await h.cookingLogOutbox.all()).single.entryId);
      final id = await h.cookingLog.log(
          recipeId: 'r1', recipeName: 'Soup', cookedOn: DateTime(2026, 12, 7), servings: 2, preparedBy: ['elena', 'milo']);

      final entry = (await h.db.select(h.db.cookingLogEntries).get()).firstWhere((e) => e.id == id);

      expect(CookingLogRepository.preparers(entry), ['elena', 'milo']);
      expect((await h.cookingLogOutbox.all()).single.payload['preparedByPersonIds'], ['elena', 'milo']);
    });

    test('a pull brings who cooked it, and an older server answer without the field means nobody', () async {
      final withPeople = CookingLogEntryDto.fromJson({
        'id': 'e1',
        'recipeId': 'r1',
        'recipeName': 'Soup',
        'cookedOn': '2026-12-02',
        'servings': 2,
        'createdAt': '2026-12-02T18:00:00Z',
        'preparedByPersonIds': ['elena'],
      });
      final without = CookingLogEntryDto.fromJson({
        'id': 'e2',
        'recipeId': 'r1',
        'recipeName': 'Soup',
        'cookedOn': '2026-12-03',
        'servings': 2,
        'createdAt': '2026-12-03T18:00:00Z',
      });

      await h.cookingLog.applyPull(upserts: [withPeople, without], removeIds: {});

      final rows = {for (final e in await h.db.select(h.db.cookingLogEntries).get()) e.id: e};
      expect(CookingLogRepository.preparers(rows['e1']!), ['elena']);
      expect(CookingLogRepository.preparers(rows['e2']!), isEmpty);
    });

    test('the sender posts who cooked it', () async {
      final client = _MockClient();
      when(() => client.postJson(any(), any(), headers: any(named: 'headers'))).thenAnswer((_) async => null);
      await h.cookingLogOutbox.deleteAllForEntry((await h.cookingLogOutbox.all()).single.entryId);
      await h.cookingLog.log(recipeId: 'r1', recipeName: 'Soup', cookedOn: DateTime(2026, 12, 7), servings: 2, preparedBy: ['milo']);

      await HttpCookingLogSender(client).send((await h.cookingLogOutbox.all()).single);

      final body = verify(() => client.postJson('/api/cooking-log', captureAny(), headers: any(named: 'headers')))
          .captured
          .single as Map<String, dynamic>;
      expect(body['preparedByPersonIds'], ['milo']);
    });
  });

  group('who is ticked by default', () {
    late _MockClient client;
    late SharedPreferences prefs;

    setUp(() async {
      client = _MockClient();
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
    });

    test('asks the server, remembers the answer, and uses the remembered one when offline', () async {
      when(() => client.getJson('/api/user/me')).thenAnswer((_) async => {'personId': 'elena'});
      final lookup = CachedUserPersonLookup(client, prefs, 'u1');

      expect(await lookup.personId(), 'elena');
      when(() => client.getJson('/api/user/me')).thenThrow(Exception('offline'));

      expect(await lookup.personId(), 'elena');
    });

    test('a user linked to nobody, or offline the very first time, gives no default', () async {
      when(() => client.getJson('/api/user/me')).thenAnswer((_) async => {'personId': null});
      expect(await CachedUserPersonLookup(client, prefs, 'u1').personId(), isNull);

      when(() => client.getJson('/api/user/me')).thenThrow(Exception('offline'));
      expect(await CachedUserPersonLookup(client, prefs, 'u2').personId(), isNull);
    });

    test('each signed-in user has their own remembered answer', () async {
      when(() => client.getJson('/api/user/me')).thenAnswer((_) async => {'personId': 'elena'});
      await CachedUserPersonLookup(client, prefs, 'u1').personId();
      when(() => client.getJson('/api/user/me')).thenThrow(Exception('offline'));

      expect(await CachedUserPersonLookup(client, prefs, 'u2').personId(), isNull);
    });
  });

  group('screen', () {
    final routes = [
      GoRoute(path: '/recipes/:id', builder: (_, s) => RecipeDetailScreen(recipeId: s.pathParameters['id']!)),
    ];

    Future<void> open(WidgetTester tester) async {
      tester.view.physicalSize = const Size(800, 3200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await pumpRouted(tester, routes, '/recipes/r1', [...h.overrides, sharedPreferencesProvider.overrideWithValue(prefs)]);
    }

    Future<void> openDialog(WidgetTester tester) async {
      final button = find.byKey(const Key('cooked-button'));
      await tester.scrollUntilVisible(button, 300, scrollable: find.byType(Scrollable).first);
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();
    }

    testWidgets('the dialog offers the people, ticks the users own person, and logs who cooked', (tester) async {
      await seedPeople();
      h.personLookup.mine = 'milo';
      await open(tester);

      await openDialog(tester);
      expect(tester.widget<FilterChip>(find.byKey(const Key('cooked-by-milo'))).selected, isTrue);
      expect(tester.widget<FilterChip>(find.byKey(const Key('cooked-by-elena'))).selected, isFalse);
      await tester.tap(find.byKey(const Key('cooked-by-elena')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('cooked-log')));
      await tester.pumpAndSettle();

      final queued = (await h.cookingLogOutbox.all()).last;
      expect(queued.payload['preparedByPersonIds'], ['elena', 'milo']); // by name, as the people are listed
      await unmountAll(tester);
    });

    testWidgets('unticking everyone logs nobody', (tester) async {
      await seedPeople();
      h.personLookup.mine = 'milo';
      await open(tester);
      await openDialog(tester);

      await tester.tap(find.byKey(const Key('cooked-by-milo')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('cooked-log')));
      await tester.pumpAndSettle();

      expect((await h.cookingLogOutbox.all()).last.payload['preparedByPersonIds'], isNull);
      await unmountAll(tester);
    });

    testWidgets('no people on the phone: no chips', (tester) async {
      await open(tester);

      await openDialog(tester);

      expect(find.byType(FilterChip), findsNothing);
      await unmountAll(tester);
    });

    testWidgets('the history shows who cooked each entry', (tester) async {
      await seedPeople();
      await h.cookingLog.applyPull(upserts: [
        CookingLogEntryDto(
          id: 'e9',
          recipeId: 'r1',
          recipeName: 'Soup',
          cookedOn: '2026-12-05',
          servings: 2,
          createdAt: DateTime.utc(2026, 12, 5, 18),
          preparedByPersonIds: const ['elena', 'milo'],
        ),
      ], removeIds: {});
      await open(tester);

      final row = find.byKey(const Key('history-e9'));
      await tester.scrollUntilVisible(row, 300, scrollable: find.byType(Scrollable).first);
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pumpAndSettle();

      expect(find.descendant(of: row, matching: find.text('By Elena, Milo')), findsOneWidget);
      await unmountAll(tester);
    });
  });
}

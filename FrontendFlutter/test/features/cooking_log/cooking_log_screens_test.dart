import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:recipes_flutter/core/api/api_exceptions.dart';
import 'package:recipes_flutter/core/settings/settings_providers.dart';
import 'package:recipes_flutter/features/cooking/screens/cooking_screen.dart';
import 'package:recipes_flutter/features/cooking_log/api/cooking_log_api.dart';
import 'package:recipes_flutter/features/cooking_log/api/cooking_log_dto.dart';
import 'package:recipes_flutter/features/cooking_log/data/cooking_log_outbox.dart';
import 'package:recipes_flutter/features/cooking_log/data/lifestylebuddy_export.dart';
import 'package:recipes_flutter/features/cooking_log/providers/cooking_log_providers.dart';
import 'package:recipes_flutter/features/recipes/screens/recipe_detail_screen.dart';
import 'package:recipes_flutter/features/settings/screens/settings_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/edit_harness.dart';
import '../../support/fake_voice.dart';
import '../../support/recipe_fixtures.dart';

class _MockApi extends Mock implements CookingLogApi {}

class FakeSharer implements FileSharer {
  final List<(String, String)> shared = [];

  @override
  Future<void> shareJson(String filename, String content) async => shared.add((filename, content));
}

void main() {
  late EditHarness h;
  late FakeVoice voice;

  setUp(() async {
    h = EditHarness.create();
    voice = FakeVoice();
    await h.repo.applyPull(upserts: [recipeDto(id: 'r1', name: 'Soup', steps: ['Chop', 'Boil'])], removeIds: {});
  });
  tearDown(() => h.dispose());

  final routes = [
    GoRoute(
      path: '/recipes/:id',
      builder: (_, s) => RecipeDetailScreen(recipeId: s.pathParameters['id']!),
      routes: [GoRoute(path: 'cook', builder: (_, s) => CookingScreen(recipeId: s.pathParameters['id']!))],
    ),
  ];

  Future<void> open(WidgetTester tester, String location) async {
    // A tall screen, so the whole (lazy) recipe page is built and rows are never scrolled out of the tree.
    tester.view.physicalSize = const Size(800, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await pumpRouted(tester, routes, location, [
      ...h.overrides,
      ...voice.overrides,
      sharedPreferencesProvider.overrideWithValue(prefs),
    ]);
  }

  /// Drift delivers stream updates a tick after the write; give them a moment, then let the UI settle.
  Future<void> settle(WidgetTester tester) async {
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pumpAndSettle();
  }

  Future<void> scrollTo(WidgetTester tester, Finder f) async {
    await tester.scrollUntilVisible(f, 300, scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
  }

  group('recipe screen', () {
    testWidgets('"I cooked this" logs it offline and it shows in the history as waiting', (tester) async {
      await open(tester, '/recipes/r1');
      final button = find.byKey(const Key('cooked-button'));
      await scrollTo(tester, button);
      expect(find.text('Cooking history'), findsOneWidget);
      expect(find.text('Not cooked yet.'), findsOneWidget);
      await tester.tap(button);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('cooked-more')));
      await tester.pump();
      await tester.enterText(find.byKey(const Key('cooked-notes')), 'with bread');
      await tester.tap(find.byKey(const Key('cooked-log')));
      await settle(tester);

      final queued = (await h.cookingLogOutbox.all()).single;
      expect(queued.type, CookingLogCommandType.logEntry);
      expect(queued.payload['servings'], 3, reason: 'default is two portions per cook (2), plus one');
      expect(queued.payload['notes'], 'with bread');
      expect(find.text('Waiting to sync'), findsOneWidget);
      expect(find.text('Not cooked yet.'), findsNothing);
      expect(h.scheduler.edits, 1);
      await unmountAll(tester);
    });

    testWidgets('Not now logs nothing', (tester) async {
      await open(tester, '/recipes/r1');
      final button = find.byKey(const Key('cooked-button'));
      await scrollTo(tester, button);

      await tester.tap(button);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('cooked-skip')));
      await tester.pumpAndSettle();

      expect(await h.cookingLogOutbox.all(), isEmpty);
      await unmountAll(tester);
    });

    testWidgets('servings cannot go below one', (tester) async {
      await open(tester, '/recipes/r1');
      final button = find.byKey(const Key('cooked-button'));
      await scrollTo(tester, button);
      await tester.tap(button);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('cooked-less')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('cooked-less')));
      await tester.pump();

      expect(tester.widget<Text>(find.byKey(const Key('cooked-servings'))).data, '1');
      expect(tester.widget<IconButton>(find.byKey(const Key('cooked-less'))).onPressed, isNull);
      await tester.tap(find.byKey(const Key('cooked-skip')));
      await tester.pumpAndSettle();
      await unmountAll(tester);
    });

    testWidgets('a synced entry shows its notes and can be deleted (queued)', (tester) async {
      await h.cookingLog.applyPull(upserts: [_entry('e1')], removeIds: {});
      await open(tester, '/recipes/r1');
      final delete = find.byKey(const Key('history-delete-e1'));
      await scrollTo(tester, delete);
      expect(find.text('tasty'), findsOneWidget);
      await tester.tap(delete);
      await settle(tester);

      expect(find.byKey(const Key('history-e1')), findsNothing);
      expect((await h.cookingLogOutbox.all()).single.type, CookingLogCommandType.deleteEntry);
      await unmountAll(tester);
    });

    testWidgets('a refused entry is flagged with the reason and can be dismissed', (tester) async {
      await h.cookingLog.log(recipeId: 'r1', recipeName: 'Soup', cookedOn: DateTime(2026, 12, 7), servings: 2);
      await h.cookingLogOutbox.reject((await h.cookingLogOutbox.all()).single.id, 'Recipe not found');
      await open(tester, '/recipes/r1');
      final dismiss = find.byWidgetPredicate((w) => w.key.toString().contains('history-dismiss-'));
      await scrollTo(tester, dismiss);

      expect(find.textContaining('Could not be saved: Recipe not found'), findsOneWidget);
      await tester.tap(dismiss);
      await settle(tester);

      expect(await h.cookingLogOutbox.all(), isEmpty);
      expect(find.text('Not cooked yet.'), findsOneWidget);
      await unmountAll(tester);
    });
  });

  group('cooking mode', () {
    Future<void> toLastStep(WidgetTester tester) async {
      await tester.tap(find.byKey(const Key('cook-next')));
      await tester.pumpAndSettle();
    }

    testWidgets('Finish offers to log; Log it queues the entry, confirms, and closes cooking mode', (tester) async {
      await open(tester, '/recipes/r1/cook');
      await toLastStep(tester);

      await tester.tap(find.byKey(const Key('cook-finish')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('cooked-log')));
      await tester.pumpAndSettle();

      final queued = (await h.cookingLogOutbox.all()).single;
      expect(queued.type, CookingLogCommandType.logEntry);
      expect(queued.payload['recipeId'], 'r1');
      expect(find.text('Added to your cooking history'), findsOneWidget);
      expect(find.byKey(const Key('cook-step-text')), findsNothing, reason: 'left cooking mode');
      expect(voice.output.speaking.value, isFalse);
      await unmountAll(tester);
    });
  });

  group('LifeStyleBuddy export', () {
    late _MockApi api;
    late FakeSharer sharer;

    setUp(() {
      api = _MockApi();
      sharer = FakeSharer();
    });

    LifeStyleBuddyExport export() => LifeStyleBuddyExport(api, sharer, clock: () => DateTime(2026, 12, 7));

    test('hands the server file on untouched, named with the date', () async {
      const body = '[{"timestamp":"2026-06-01T12:00:00.000Z","category":"cooking","attribute":"INT","title":"Soup"}]';
      when(() => api.exportLifeStyleBuddy()).thenAnswer((_) async => body);

      final count = await export().run();

      expect(count, 1);
      expect(sharer.shared.single.$1, 'recipes-lifestylebuddy-2026-12-07.json');
      expect(sharer.shared.single.$2, body);
      expect(jsonDecode(sharer.shared.single.$2), isA<List>());
    });

    test('an empty history shares nothing', () async {
      when(() => api.exportLifeStyleBuddy()).thenAnswer((_) async => '[]');

      expect(await export().run(), 0);
      expect(sharer.shared, isEmpty);
    });

    test('something that is not a JSON array is refused, never shared', () async {
      when(() => api.exportLifeStyleBuddy()).thenAnswer((_) async => '{"oops":true}');

      await expectLater(export().run(), throwsFormatException);
      expect(sharer.shared, isEmpty);
    });

    testWidgets('settings: the tile exports; offline shows one plain line; empty says so', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      var call = 0;
      when(() => api.exportLifeStyleBuddy()).thenAnswer((_) async {
        call++;
        if (call == 1) throw const NetworkException();
        return call == 2 ? '[]' : '[{"title":"x"}]';
      });

      await pumpRouted(tester, [
        GoRoute(path: '/', builder: (_, _) => const SettingsScreen()),
      ], '/', [
        ...h.overrides,
        sharedPreferencesProvider.overrideWithValue(prefs),
        lifeStyleBuddyExportProvider.overrideWithValue(export()),
      ]);
      final tile = find.byKey(const Key('export-lifestylebuddy'));
      await tester.scrollUntilVisible(tile, 200, scrollable: find.byType(Scrollable).first);
      await tester.ensureVisible(tile);
      await tester.pumpAndSettle();

      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(find.text('The export needs a connection. Try again when you are online.'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5)); // let the snackbar expire; the next one would queue behind it
      await tester.pumpAndSettle();

      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(find.text('Nothing to export yet.'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(sharer.shared, hasLength(1));
      await unmountAll(tester);
    });
  });
}

/// A server entry for recipe r1 with a note.
CookingLogEntryDto _entry(String id) => CookingLogEntryDto(
      id: id,
      recipeId: 'r1',
      recipeName: 'Soup',
      cookedOn: '2026-12-01',
      servings: 2,
      notes: 'tasty',
      createdAt: DateTime.utc(2026, 12, 1),
    );

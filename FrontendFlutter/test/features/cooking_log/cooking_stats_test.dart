import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:recipes_flutter/core/db/app_database.dart';
import 'package:recipes_flutter/features/cooking_log/screens/cooking_stats_screen.dart';
import 'package:recipes_flutter/features/home/providers/home_providers.dart';

import '../../support/edit_harness.dart';
import '../../support/recipe_fixtures.dart';

void main() {
  late EditHarness h;

  setUp(() async {
    h = EditHarness.create();
    await h.repo.applyPull(
      upserts: [
        recipeDto(id: 'r1', name: 'Soup', recipeType: 1, origin: 1),
        recipeDto(id: 'r2', name: 'Pancakes', recipeType: 2, origin: 2),
        recipeDto(id: 'r3', name: 'Stew', recipeType: 1, origin: 1),
        recipeDto(id: 'r4', name: 'Old', recipeType: 1, origin: 1, averageStars: 4.8),
      ],
      removeIds: {},
    );
    await h.db.into(h.db.refPersons).insert(RefPersonsCompanion.insert(id: 'pe1', name: 'Elena'));
    await h.db.into(h.db.refHouseholdPersons).insert(RefHouseholdPersonsCompanion.insert(householdId: 'h1', personId: 'pe1'));
  });
  tearDown(() => h.dispose());

  Future<void> cook(String recipeId, String name, String on, {List<String> by = const []}) =>
      h.cookingLog.log(recipeId: recipeId, recipeName: name, cookedOn: DateTime.parse(on), servings: 2, preparedBy: by);

  /// December: Soup three times, Pancakes and Stew once; Old a long time ago.
  Future<void> cookDecember() async {
    await cook('r4', 'Old', '2026-08-01');
    await cook('r1', 'Soup', '2026-12-01', by: ['pe1']);
    await cook('r1', 'Soup', '2026-12-04');
    await cook('r2', 'Pancakes', '2026-12-05');
    await cook('r1', 'Soup', '2026-12-08');
    await cook('r3', 'Stew', '2026-12-09');
  }

  group('data', () {
    test('counts per recipe, most cooked first, then the latest', () async {
      await cook('r1', 'Soup', '2026-12-01');
      await cook('r2', 'Pancakes', '2026-12-05');
      await cook('r2', 'Pancakes', '2026-12-03');
      await cook('r3', 'Stew', '2026-12-06');
      await cook('r1', 'Soup', '2026-12-02');

      final stats = await h.cookingLog.watchStats().first;

      expect([for (final s in stats) s.recipeId], ['r2', 'r1', 'r3']);
      expect([for (final s in stats) s.timesCooked], [2, 2, 1]);
      expect([for (final s in stats) s.lastCookedOn], ['2026-12-05', '2026-12-02', '2026-12-06']);
    });

    test('uses the recipes current name and leaves out recipes no longer on the phone', () async {
      await cook('r1', 'Old name', '2026-12-01');
      await cook('gone', 'Deleted recipe', '2026-12-02');

      final stats = await h.cookingLog.watchStats().first;

      expect(stats.map((s) => s.recipeName), ['Soup']);
    });

    test('nothing cooked gives an empty list', () async {
      expect(await h.cookingLog.watchStats().first, isEmpty);
    });

    test('entries carry the recipe type, cuisine and rating, and keep recipes that left the phone', () async {
      await cook('r2', 'Pancakes', '2026-12-05', by: ['pe1']);
      await cook('gone', 'Deleted recipe', '2026-12-06');

      final entries = await h.cookingLog.watchEntries().first;

      final pancakes = entries.singleWhere((e) => e.recipeId == 'r2');
      expect([pancakes.type, pancakes.origin, pancakes.stars, pancakes.cooks], [2, 2, 5.0, ['pe1']]);
      final gone = entries.singleWhere((e) => e.recipeId == 'gone');
      expect([gone.name, gone.type, gone.origin, gone.stars], ['Deleted recipe', null, null, null]);
    });
  });

  group('screen', () {
    final routes = [
      GoRoute(path: '/', builder: (_, _) => const Scaffold(body: Text('home'))),
      GoRoute(path: '/cooking-stats', builder: (_, _) => const CookingStatsScreen()),
      GoRoute(path: '/recipes/:id', builder: (_, s) => Scaffold(body: Text('recipe ${s.pathParameters['id']}'))),
    ];

    List<Override> overrides() => [...h.overrides, homeClockProvider.overrideWithValue(() => DateTime(2026, 12, 9))];

    Future<void> open(WidgetTester tester, {String locale = 'en'}) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await pumpRouted(tester, routes, '/cooking-stats', overrides(), locale: locale);
    }

    Future<void> tab(WidgetTester tester, int i) async {
      await tester.ensureVisible(find.byKey(Key('stats-tab-$i'))); // the strip scrolls on a narrow phone
      await tester.tap(find.byKey(Key('stats-tab-$i')));
      await tester.pumpAndSettle();
    }

    String kpi(String key) => find
        .descendant(of: find.byKey(Key(key)), matching: find.byType(Text))
        .evaluate()
        .map((e) => (e.widget as Text).data)
        .first!;

    testWidgets('says so when nothing was cooked yet', (tester) async {
      await open(tester);

      expect(find.textContaining('Nothing cooked yet'), findsOneWidget);
      await unmountAll(tester);
    });

    testWidgets('overview: this month in numbers, a podium and a nudge about a forgotten favourite', (tester) async {
      await cookDecember();
      await open(tester);

      expect(find.text('December 2026'), findsOneWidget);
      expect(kpi('kpi-times'), '5');
      expect(kpi('kpi-recipes'), '3');
      expect(kpi('kpi-servings'), '10');
      expect(find.descendant(of: find.byKey(const Key('kpi-streak')), matching: find.text('2 days')), findsOneWidget,
          reason: '4 and 5 December, and 8 and 9, are the longest runs');
      expect(find.text('now: 2 days'), findsOneWidget);
      expect(find.byKey(const Key('podium-r1')), findsOneWidget);
      expect(find.text('3×'), findsOneWidget);
      expect(find.textContaining('Old has not been cooked for 130 days'), findsOneWidget);

      await tester.tap(find.byKey(const Key('stats-nudge')));
      await tester.pumpAndSettle();
      expect(find.text('recipe r4'), findsOneWidget);
      await unmountAll(tester);
    });

    testWidgets('the period can move back and forward, change kind and go to all time', (tester) async {
      await cookDecember();
      await open(tester);

      await tester.tap(find.byKey(const Key('period-previous')));
      await tester.pumpAndSettle();
      expect(find.text('November 2026'), findsOneWidget);
      expect(kpi('kpi-times'), '0');
      expect(find.byKey(const Key('stats-none')), findsOneWidget);

      await tester.tap(find.byKey(const Key('period-kind')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('period-year')));
      await tester.pumpAndSettle();
      expect(find.text('2026'), findsOneWidget);
      expect(kpi('kpi-times'), '6');

      await tester.tap(find.byKey(const Key('period-kind')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('period-all')));
      await tester.pumpAndSettle();
      expect(find.text('All time'), findsOneWidget);
      expect(tester.widget<IconButton>(find.byKey(const Key('period-next'))).onPressed, isNull);
      await unmountAll(tester);
    });

    testWidgets('ranking: most cooked first, other sorts, a filter and clearing it, and a tap opens the recipe', (tester) async {
      await cookDecember();
      await open(tester);
      await tab(tester, 1);

      final rows = find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key as ValueKey<String>).value.startsWith('rank-'));
      expect([for (final w in tester.widgetList(rows)) (w.key as ValueKey<String>).value], ['rank-r1', 'rank-r3', 'rank-r2']);

      await tester.tap(find.byKey(const Key('sort-forgotten')));
      await tester.pumpAndSettle();
      expect((tester.widgetList(rows).first.key as ValueKey<String>).value, 'rank-r4', reason: 'Old has waited the longest');

      await tester.tap(find.byKey(const Key('filter-type')));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(PopupMenuItem<int>).at(2)); // all, type 1, type 2
      await tester.pumpAndSettle();
      expect([for (final w in tester.widgetList(rows)) (w.key as ValueKey<String>).value], ['rank-r2']);

      await tester.tap(find.byKey(const Key('filter-clear')));
      await tester.pumpAndSettle();
      expect(tester.widgetList(rows).length, 4);

      await tester.tap(find.byKey(const Key('rank-r3')));
      await tester.pumpAndSettle();
      expect(find.text('recipe r3'), findsOneWidget);
      await unmountAll(tester);
    });

    testWidgets('ranking: a filter nothing matches says so', (tester) async {
      await cookDecember();
      await open(tester);
      await tab(tester, 1);

      await tester.tap(find.byKey(const Key('filter-cook')));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(PopupMenuItem<int>).at(1)); // Elena
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('filter-type')));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(PopupMenuItem<int>).at(2)); // type 2: Elena only cooked Soup
      await tester.pumpAndSettle();

      expect(find.textContaining('Nothing matches'), findsOneWidget);
      await unmountAll(tester);
    });

    testWidgets('calendar: marks the days, shows today first, and a tap shows that day', (tester) async {
      await cookDecember();
      await open(tester);
      await tab(tester, 2);

      expect(find.text('December 2026'), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('calendar-days')), matching: find.text('5 of 9 days with cooking')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('calendar-streak')), matching: find.textContaining('streak: 2 days')), findsOneWidget);
      expect(find.byKey(Key('entry-${(await h.cookingLog.watchEntries().first).firstWhere((e) => e.recipeId == 'r3').id}')), findsOneWidget,
          reason: 'today (the 9th) is open: Stew');

      await tester.tap(find.byKey(const Key('day-1')));
      await tester.pumpAndSettle();
      expect(find.text('Soup'), findsOneWidget);
      expect(find.textContaining('cooked by Elena'), findsOneWidget);

      await tester.tap(find.byKey(const Key('day-2')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('calendar-none')), findsOneWidget);

      await tester.tap(find.byKey(const Key('period-previous')));
      await tester.pumpAndSettle();
      expect(find.text('November 2026'), findsOneWidget);
      expect(find.byKey(const Key('calendar-selected')), findsNothing, reason: 'the pick is dropped with the month');
      await unmountAll(tester);
    });

    testWidgets('the calendar stays on months when the other tabs show a year', (tester) async {
      await cookDecember();
      await open(tester);
      await tester.tap(find.byKey(const Key('period-kind')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('period-year')));
      await tester.pumpAndSettle();

      await tab(tester, 2);

      expect(find.text('December 2026'), findsOneWidget);
      await unmountAll(tester);
    });

    testWidgets('breakdown: share by dish type, who cooked, cuisine', (tester) async {
      await cookDecember();
      await open(tester);
      await tab(tester, 3);

      expect(find.byKey(const Key('type-donut')), findsOneWidget);
      expect(tester.widget<Text>(find.byKey(const Key('type-1'))).data, '80%');
      expect(tester.widget<Text>(find.byKey(const Key('type-2'))).data, '20%');
      expect(tester.widget<Text>(find.byKey(const Key('cook-pe1'))).data, '1');
      expect(tester.widget<Text>(find.byKey(const Key('cook-null'))).data, '4');
      expect(find.byKey(const Key('origin-1')), findsOneWidget);
      await unmountAll(tester);
    });

    testWidgets('every tab fits a 360 dp phone with large text, in English and Bulgarian', (tester) async {
      await cookDecember();
      for (final locale in ['en', 'bg']) {
        tester.view.physicalSize = const Size(360 * 3, 800 * 3);
        tester.view.devicePixelRatio = 3;
        tester.platformDispatcher.textScaleFactorTestValue = 1.3;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearAllTestValues);
        await pumpRouted(tester, routes, '/cooking-stats', overrides(), locale: locale);

        for (var i = 0; i < 4; i++) {
          await tab(tester, i);
          expect(tester.takeException(), isNull, reason: 'tab $i in $locale');
        }
        await unmountAll(tester);
      }
    });
  });
}

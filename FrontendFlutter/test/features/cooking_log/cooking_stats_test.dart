import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:recipes_flutter/core/settings/settings_providers.dart';
import 'package:recipes_flutter/features/cooking_log/screens/cooking_stats_screen.dart';
import 'package:recipes_flutter/features/settings/screens/settings_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/edit_harness.dart';
import '../../support/recipe_fixtures.dart';

void main() {
  late EditHarness h;

  setUp(() async {
    h = EditHarness.create();
    await h.repo.applyPull(
      upserts: [recipeDto(id: 'r1', name: 'Soup'), recipeDto(id: 'r2', name: 'Pancakes'), recipeDto(id: 'r3', name: 'Stew')],
      removeIds: {},
    );
  });
  tearDown(() => h.dispose());

  Future<void> cook(String recipeId, String name, String on) =>
      h.cookingLog.log(recipeId: recipeId, recipeName: name, cookedOn: DateTime.parse(on), servings: 2);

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
  });

  group('screen', () {
    final routes = [
      GoRoute(path: '/settings', builder: (_, _) => const SettingsScreen()),
      GoRoute(path: '/cooking-stats', builder: (_, _) => const CookingStatsScreen()),
      GoRoute(path: '/recipes/:id', builder: (_, s) => Scaffold(body: Text('recipe ${s.pathParameters['id']}'))),
    ];

    testWidgets('lists the recipes with how often and when last, and opens the recipe on tap', (tester) async {
      await cook('r1', 'Soup', '2026-12-01');
      await cook('r1', 'Soup', '2026-12-04');
      await cook('r2', 'Pancakes', '2026-11-20');
      await pumpRouted(tester, routes, '/cooking-stats', h.overrides);

      expect(find.descendant(of: find.byKey(const Key('stat-r1')), matching: find.text('2 times')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('stat-r1')), matching: find.textContaining('Dec 4, 2026')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('stat-r2')), matching: find.text('1 time')), findsOneWidget);

      await tester.tap(find.byKey(const Key('stat-r2')));
      await tester.pumpAndSettle();

      expect(find.text('recipe r2'), findsOneWidget);
      await unmountAll(tester);
    });

    testWidgets('says so when nothing was cooked yet', (tester) async {
      await pumpRouted(tester, routes, '/cooking-stats', h.overrides);

      expect(find.textContaining('Nothing cooked yet'), findsOneWidget);
      await unmountAll(tester);
    });

    testWidgets('settings opens it', (tester) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await pumpRouted(tester, routes, '/settings', [...h.overrides, sharedPreferencesProvider.overrideWithValue(prefs)]);

      final tile = find.byKey(const Key('open-cooking-stats'));
      await tester.ensureVisible(tile);
      await tester.pumpAndSettle();
      await tester.tap(tile);
      await tester.pumpAndSettle();

      expect(find.byType(CookingStatsScreen), findsOneWidget);
      await unmountAll(tester);
    });
  });
}

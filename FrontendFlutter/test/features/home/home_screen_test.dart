import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:recipes_flutter/core/db/app_database.dart';
import 'package:recipes_flutter/core/l10n/app_localizations.dart';
import 'package:recipes_flutter/core/settings/settings_providers.dart';
import 'package:recipes_flutter/features/home/logic/home_summary.dart';
import 'package:recipes_flutter/features/home/providers/home_providers.dart';
import 'package:recipes_flutter/features/home/screens/home_screen.dart';
import 'package:recipes_flutter/features/home/widgets/plate.dart';
import 'package:recipes_flutter/features/meal_plans/data/meal_plan_outbox.dart';
import 'package:recipes_flutter/features/meal_plans/data/meal_plan_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/edit_harness.dart';
import '../../support/recipe_fixtures.dart';

ExpenseRow _expense(String date, int cents, [String currency = 'BGN']) => ExpenseRow(
      id: '$date-$cents-$currency',
      amountCents: cents,
      currency: currency,
      expenseDate: date,
      category: 1,
      description: '',
      sourceType: 1,
      createdAt: DateTime.utc(2026),
    );

MealPlanEntryRow _entry(String id, String recipeId, String name, int mealType) => MealPlanEntryRow(
      id: id,
      planId: 'p1',
      recipeId: recipeId,
      recipeName: name,
      plannedDate: '2026-12-08',
      mealType: mealType,
      scope: 1,
      people: '',
      personIds: '',
      assignments: '[]',
    );

void main() {
  group('monthSpend', () {
    final now = DateTime(2026, 12, 8);

    test('adds up only this month', () {
      final total = monthSpend([_expense('2026-12-01', 1050), _expense('2026-12-08', 200), _expense('2026-11-30', 999)], now);
      expect(total!.cents, 1250);
      expect(total.currency, 'BGN');
    });

    test('nothing this month gives null', () {
      expect(monthSpend([_expense('2026-11-30', 999)], now), isNull);
      expect(monthSpend(const [], now), isNull);
    });

    test('with several currencies it shows the one used most, never a mix', () {
      final total = monthSpend(
          [_expense('2026-12-01', 100, 'EUR'), _expense('2026-12-02', 300, 'EUR'), _expense('2026-12-03', 5000)], now);
      expect(total!.currency, 'EUR');
      expect(total.cents, 400);
    });
  });

  group('meals on a day', () {
    late EditHarness h;
    late MealPlanRepository plans;

    setUp(() async {
      h = EditHarness.create();
      plans = MealPlanRepository(h.db, MealPlanOutbox(h.db));
      await h.repo.applyPull(upserts: [recipeDto(id: 'r1', name: 'Soup')], removeIds: {});
      await h.db.into(h.db.mealPlans).insert(MealPlansCompanion.insert(id: 'p1', name: 'Week', updatedAt: DateTime.utc(2026)));
      Future<void> add(String id, String recipeId, String date, int mealType) =>
          h.db.into(h.db.mealPlanEntries).insert(MealPlanEntriesCompanion.insert(
                id: id,
                planId: 'p1',
                recipeId: recipeId,
                recipeName: 'Name $id',
                plannedDate: date,
                mealType: mealType,
                scope: 1,
              ));
      await add('dinner', 'r1', '2026-12-08', 3);
      await add('breakfast', 'r-missing', '2026-12-08', 1);
      await add('tomorrow', 'r1', '2026-12-09', 2);
    });
    tearDown(() => h.dispose());

    test('only that day, breakfast first, and says whether the recipe is on the phone', () async {
      final meals = await plans.watchOn('2026-12-08').first;

      expect([for (final m in meals) m.entry.id], ['breakfast', 'dinner']);
      expect([for (final m in meals) m.recipeHere], [false, true]);
    });
  });

  group('screen', () {
    late EditHarness h;

    setUp(() => h = EditHarness.create());
    tearDown(() => h.dispose());

    final routes = [
      GoRoute(
        path: '/',
        builder: (_, _) => const HomeScreen(),
        routes: [
          for (final p in ['recipes', 'recipes/new', 'recipes/import', 'recipes/:id', 'recipes/:id/cook', 'plans',
            'plans/suggest', 'shopping', 'cooking-stats', 'expenses', 'people', 'units', 'settings'])
            GoRoute(path: p, builder: (_, s) => Scaffold(body: Text('at ${s.uri.path}'))),
        ],
      ),
    ];

    Future<void> open(WidgetTester tester, {HomeSummary summary = const HomeSummary(), List<PlannedMeal> today = const []}) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pumpRouted(tester, routes, '/', [
        ...h.overrides,
        homeSummaryProvider.overrideWithValue(summary),
        todayMealsProvider.overrideWith((ref) => Stream.value(today)),
        homeClockProvider.overrideWithValue(() => DateTime(2026, 12, 8)),
      ]);
    }

    String text(Key key) => [
          for (final t in find.descendant(of: find.byKey(key), matching: find.byType(Text)).evaluate())
            (t.widget as Text).data ?? '',
        ].join(' | ');

    testWidgets('the plate quarters and the boxes under it show what is on the phone, with the date', (tester) async {
      await open(tester,
          summary: const HomeSummary(
            recipes: 42,
            plans: 1,
            toBuy: 7,
            timesCooked: 18,
            mostCooked: 'Banitsa',
            people: 5,
            monthSpend: MoneyTotal(31250, 'BGN'),
          ));

      expect(find.text('Tuesday, December 8'), findsOneWidget);
      expect(text(const Key('home-recipes')), 'Recipes | 42 recipes');
      expect(text(const Key('home-plans')), 'Meal plans | 1 plan');
      expect(text(const Key('home-shopping')), 'Shopping | 7 to buy');
      expect(text(const Key('home-cooked')), 'Statistics | Top: Banitsa');
      expect(text(const Key('home-expenses')), contains('This month: 312.50 BGN'));
      expect(text(const Key('home-people')), 'People | 5 people');
      expect(text(const Key('home-units')), 'Measurement units | Needs internet');
      await unmountAll(tester);
    });

    testWidgets('an empty phone reads plainly, not as zeros', (tester) async {
      await open(tester);

      expect(text(const Key('home-recipes')), contains('No recipes yet'));
      expect(text(const Key('home-plans')), contains('No plans yet'));
      expect(text(const Key('home-shopping')), contains('Nothing left to buy'));
      expect(text(const Key('home-cooked')), contains('Nothing cooked yet'));
      expect(text(const Key('home-expenses')), contains('Nothing spent this month'));
      expect(text(const Key('home-people')), contains('No one yet'));
      await unmountAll(tester);
    });

    testWidgets('a corner takes no taps on its cut-away part: the plate under it gets them', (tester) async {
      await open(tester);

      // 800 x 2400 view: the body is 800 wide and 2344 high under the 56 px bar, so the plate's centre is at (400, 1228)
      // on screen. This point lies in the top-right corner's box but inside the plate's top-right quarter.
      await tester.tapAt(const Offset(520, 1128));
      await tester.pumpAndSettle();
      expect(find.text('at /plans'), findsOneWidget);
      await unmountAll(tester);
    });

    testWidgets('nothing planned today: the middle of the plate says so and opens the meal plans', (tester) async {
      await open(tester);

      expect(find.text('Nothing planned'), findsOneWidget);
      await tester.tap(find.byKey(const Key('plate-cook')));
      await tester.pumpAndSettle();
      expect(find.text('at /plans'), findsOneWidget);
      await unmountAll(tester);
    });

    testWidgets('one meal today: Cook in the middle of the plate goes straight into cooking mode', (tester) async {
      await open(tester, today: [PlannedMeal(entry: _entry('e2', 'r1', 'Bean soup', 3), recipeHere: true)]);

      expect(find.text('Bean soup'), findsOneWidget);
      await tester.tap(find.byKey(const Key('plate-cook')));
      await tester.pumpAndSettle();
      expect(find.text('at /recipes/r1/cook'), findsOneWidget);
      await unmountAll(tester);
    });

    testWidgets('several meals today: Cook asks which; a recipe not on the phone cannot be cooked', (tester) async {
      await open(tester, today: [
        PlannedMeal(entry: _entry('e1', 'r-missing', 'Oats', 1), recipeHere: false),
        PlannedMeal(entry: _entry('e2', 'r1', 'Bean soup', 3), recipeHere: true),
      ]);

      expect(find.text('Bean soup +1'), findsOneWidget, reason: 'the plate names a meal that can be cooked');
      await tester.tap(find.byKey(const Key('plate-cook')));
      await tester.pumpAndSettle();
      expect(find.text('Dinner'), findsOneWidget);
      expect(tester.widget<ButtonStyleButton>(find.byKey(const Key('today-cook-e1'))).onPressed, isNull);

      await tester.tap(find.byKey(const Key('today-cook-e2')));
      await tester.pumpAndSettle();
      expect(find.text('at /recipes/r1/cook'), findsOneWidget);
      await unmountAll(tester);
    });

    for (final (key, path) in [
      ('home-recipes', '/recipes'),
      ('home-plans', '/plans'),
      ('home-shopping', '/shopping'),
      ('home-cooked', '/cooking-stats'),
      ('home-expenses', '/expenses'),
      ('home-people', '/people'),
      ('home-units', '/units'),
      ('open-settings', '/settings'),
    ]) {
      testWidgets('$key opens $path, and back returns home', (tester) async {
        await open(tester);

        await tester.tap(find.byKey(Key(key)));
        await tester.pumpAndSettle();
        expect(find.text('at $path'), findsOneWidget);

        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.byType(HomeScreen), findsOneWidget);
        await unmountAll(tester);
      });
    }

    testWidgets('new recipe, import and suggest a plan are not offered here (they live on their own screens)', (tester) async {
      await open(tester);

      expect(find.text('New recipe'), findsNothing);
      expect(find.text('Import a recipe'), findsNothing);
      expect(find.text('Suggest a plan'), findsNothing);
      await unmountAll(tester);
    });

    testWidgets('the sun/moon button switches between light and dark and remembers it', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final container = ProviderContainer(overrides: [
        ...h.overrides,
        sharedPreferencesProvider.overrideWithValue(prefs),
        homeSummaryProvider.overrideWithValue(const HomeSummary()),
        todayMealsProvider.overrideWith((ref) => Stream.value(const <PlannedMeal>[])),
      ]);
      addTearDown(container.dispose);
      await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: Consumer(
          builder: (context, ref, _) => MaterialApp(
            themeMode: ref.watch(settingsProvider).themeMode,
            theme: ThemeData.light(),
            darkTheme: ThemeData.dark(),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            locale: const Locale('en'),
            home: const HomeScreen(),
          ),
        ),
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('toggle-brightness')));
      await tester.pumpAndSettle();
      expect(container.read(settingsProvider).themeMode, ThemeMode.dark);
      expect(prefs.getString('settings.themeMode'), 'dark');

      await tester.tap(find.byKey(const Key('toggle-brightness')));
      await tester.pumpAndSettle();
      expect(container.read(settingsProvider).themeMode, ThemeMode.light);
      await unmountAll(tester);
    });

    testWidgets('no plate quarter shrinks its text, even with long Bulgarian lines (they wrap instead)', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await pumpRouted(tester, routes, '/', [
        ...h.overrides,
        homeSummaryProvider.overrideWithValue(const HomeSummary(
            recipes: 120, plans: 12, toBuy: 123, mostCooked: 'Пиле с ориз и зеленчуци на фурна')),
        todayMealsProvider.overrideWith((ref) => Stream.value(const <PlannedMeal>[])),
        homeClockProvider.overrideWithValue(() => DateTime(2026, 12, 8)),
      ], locale: 'bg');

      for (final key in ['home-recipes', 'home-plans', 'home-shopping', 'home-cooked']) {
        final fitted = find.descendant(of: find.byKey(Key(key)), matching: find.byType(FittedBox));
        final box = tester.renderObject<RenderBox>(fitted);
        final child = (box as RenderFittedBox).child!;
        expect(child.size.height, lessThanOrEqualTo(box.size.height + 0.01), reason: '$key shrank its text');
        expect(child.size.width, lessThanOrEqualTo(box.size.width + 0.01), reason: '$key shrank its text');
      }
      expect(find.text('Статистика'), findsOneWidget);
      await unmountAll(tester);
    });

    testWidgets('the words of every quarter stay clear of the rim and of the Cook button', (tester) async {
      for (final width in [360.0, 411.0]) {
        tester.view.physicalSize = Size(width * 3, 2400);
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);
        await pumpRouted(tester, routes, '/', [
          ...h.overrides,
          homeSummaryProvider.overrideWithValue(const HomeSummary(
              recipes: 128, plans: 12, toBuy: 123, mostCooked: 'Бъркани яйца със сирен и домати')),
          todayMealsProvider.overrideWith((ref) => Stream.value(const <PlannedMeal>[])),
          homeClockProvider.overrideWithValue(() => DateTime(2026, 12, 8)),
        ], locale: 'bg');

        final plate = tester.getRect(find.byType(HomePlate));
        final centre = plate.center;
        final rim = plate.width / 2;
        final cookRadius = tester.getSize(find.byKey(const Key('plate-cook'))).width / 2;
        for (final key in ['home-recipes', 'home-plans', 'home-shopping', 'home-cooked']) {
          for (final w in find.descendant(of: find.byKey(Key(key)), matching: find.byType(Text)).evaluate()) {
            final r = tester.getRect(find.byWidget(w.widget));
            for (final c in [r.topLeft, r.topRight, r.bottomLeft, r.bottomRight]) {
              final d = (c - centre).distance;
              expect(d, lessThan(rim - 6), reason: '$key "${(w.widget as Text).data}" runs into the rim at $width dp');
            }
            final nearest = Offset(centre.dx.clamp(r.left, r.right), centre.dy.clamp(r.top, r.bottom));
            expect((nearest - centre).distance, greaterThan(cookRadius + 2),
                reason: '$key "${(w.widget as Text).data}" touches the Cook button at $width dp');
          }
        }
      }
      await unmountAll(tester);
    });

    testWidgets('fits a 360 dp phone without overflow, also with larger text', (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpRouted(tester, routes, '/', [
        ...h.overrides,
        homeSummaryProvider.overrideWithValue(
            const HomeSummary(recipes: 120, toBuy: 23, mostCooked: 'A very long recipe name that keeps going')),
        todayMealsProvider.overrideWith(
            (ref) => Stream.value([PlannedMeal(entry: _entry('e1', 'r1', 'A long dinner name that goes on', 3), recipeHere: true)])),
      ], locale: 'bg');

      expect(tester.takeException(), isNull);
      await unmountAll(tester);
    });
  });
}

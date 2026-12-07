import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:recipes_flutter/core/api/api_exceptions.dart';
import 'package:recipes_flutter/core/db/app_database.dart';
import 'package:recipes_flutter/core/sync/sync_providers.dart';
import 'package:recipes_flutter/features/ai/api/ai_models.dart';
import 'package:recipes_flutter/features/ai/providers/ai_providers.dart';
import 'package:recipes_flutter/features/ai/screens/suggest_plan_screen.dart';
import 'package:recipes_flutter/features/people/api/reference_dto.dart';
import 'package:recipes_flutter/features/people/data/reference_repository.dart';
import 'package:recipes_flutter/features/recipes/data/recipes_repository.dart';
import 'package:recipes_flutter/features/recipes/providers/recipes_providers.dart';

import '../../support/edit_harness.dart';
import '../../support/fake_ai.dart';
import '../../support/recipe_fixtures.dart';

PlanSuggestion suggestionOf(List<Map<String, Object?>> entries, {bool needsReview = false}) => PlanSuggestion.fromJson({
      'name': 'Week',
      'entries': entries,
      'confidence': 0.7,
      'needsReview': needsReview,
      'notes': null,
    });

Map<String, Object?> entry(String recipeId, String date, int type) => {
      'baseRecipeId': recipeId,
      'saladRecipeId': null,
      'plannedDate': date,
      'mealType': type,
      'scope': 1,
      'assignments': [
        {'personId': 'p1', 'assignedRecipeId': recipeId, 'recipeVariationId': null, 'portionMultiplier': 1, 'notes': null},
      ],
    };

void main() {
  late AppDatabase db;
  late ReferenceRepository reference;
  late RecipesRepository recipes;
  late FakeAiApi ai;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    reference = ReferenceRepository(db);
    recipes = RecipesRepository(db);
    ai = FakeAiApi();
    await reference.replaceAll(ReferenceData(
      serverTime: DateTime.utc(2026, 12, 7),
      households: const [ReferenceHouseholdDto(id: 'h1', name: 'Home', personIds: [])],
      persons: const [],
      products: const [],
    ));
    await recipes.applyPull(upserts: [recipeDto(id: 'r1', name: 'Lentil stew')], removeIds: {});
  });
  tearDown(() => db.close().timeout(const Duration(seconds: 2), onTimeout: () {}));

  final routes = [
    GoRoute(path: '/plans', builder: (_, _) => const Scaffold(body: Text('plans page'))),
    GoRoute(path: '/plans/suggest', builder: (_, _) => SuggestPlanScreen(clock: () => DateTime(2026, 12, 8))),
  ];

  Future<void> open(WidgetTester tester, {String locale = 'en'}) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final List<Override> overrides = [
      aiApiProvider.overrideWithValue(ai),
      referenceRepositoryProvider.overrideWithValue(reference),
      recipesRepositoryProvider.overrideWithValue(recipes),
      syncControllerProvider.overrideWith(FakeSyncController.new),
    ];
    await pumpRouted(tester, routes, '/plans/suggest', overrides, locale: locale);
  }

  Future<void> suggest(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('suggest-go')));
    await tester.pumpAndSettle();
  }

  testWidgets('opening the screen asks nothing; suggesting sends the household, start, days and meal types', (tester) async {
    ai.suggestion = suggestionOf([entry('r1', '2026-12-09', 3)]);
    await open(tester);
    expect(ai.asked, isEmpty);

    await tester.tap(find.byKey(const Key('suggest-meal-1')));
    await tester.pump();
    await suggest(tester);

    expect(ai.asked, ['plan:single:h1:2026-12-08:7:1,2,3']);
    expect(find.text('Lentil stew'), findsOneWidget, reason: 'recipe ids are shown by name');
    expect(find.text('Wed, Dec 9 · Dinner'), findsOneWidget);
    await unmountAll(tester);
  });

  testWidgets('the several-assistants mode uses the multi-agent route', (tester) async {
    ai.suggestion = suggestionOf([entry('r1', '2026-12-09', 3)]);
    await open(tester);

    await tester.tap(find.text('Several assistants'));
    await tester.pump();
    await suggest(tester);

    expect(ai.asked.single, startsWith('plan:multi:'));
    await unmountAll(tester);
  });

  testWidgets('nothing is created until Create; then the plan is accepted, a sync runs and the list opens', (tester) async {
    ai.suggestion = suggestionOf([entry('r1', '2026-12-09', 3), entry('r1', '2026-12-10', 3)]);
    await open(tester);
    await tester.enterText(find.byKey(const Key('suggest-name')), 'December week');
    await suggest(tester);
    expect(ai.asked.where((a) => a.startsWith('accept')), isEmpty);

    await tester.tap(find.byKey(const Key('suggest-accept')));
    await tester.pumpAndSettle();

    expect(ai.asked.last, 'accept:December week:h1:2');
    expect(find.text('plans page'), findsOneWidget);
    await unmountAll(tester);
  });

  testWidgets('the reviewed route shows the checks, and approving goes through approve before accepting', (tester) async {
    ai.workflow = WorkflowRun(
      sessionId: 's1',
      draft: suggestionOf([entry('r1', '2026-12-09', 3)]),
      gates: const [GateCheck(name: 'Variety', passed: true, message: 'Enough variety')],
      status: 'pending',
    );
    await open(tester);

    await tester.tap(find.text('Reviewed, with checks'));
    await tester.pump();
    await suggest(tester);
    expect(find.text('✓ Enough variety'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('suggest-notes')), 'looks fine');
    await tester.tap(find.byKey(const Key('suggest-accept')));
    await tester.pumpAndSettle();

    expect(ai.asked, ['workflow:7', 'approve:s1:looks fine', 'accept:Week:h1:1']);
    await unmountAll(tester);
  });

  testWidgets('a blocked workflow says why and offers no Create button', (tester) async {
    ai.workflow = const WorkflowRun(sessionId: 's1', draft: null, gates: [], blockedReason: 'Too many repeats', status: 'blocked');
    await open(tester);

    await tester.tap(find.text('Reviewed, with checks'));
    await tester.pump();
    await suggest(tester);

    expect(find.text('The checks stopped this plan: Too many repeats'), findsOneWidget);
    expect(find.byKey(const Key('suggest-accept')), findsNothing);
    await unmountAll(tester);
  });

  testWidgets('offline shows one plain line; with no meal type chosen the button is off; no household asks to sync', (tester) async {
    ai.error = const NetworkException();
    await open(tester);
    await suggest(tester);
    expect(find.text('Cannot reach the server. Check your connection.'), findsOneWidget);

    await tester.tap(find.byKey(const Key('suggest-meal-2')));
    await tester.tap(find.byKey(const Key('suggest-meal-3')));
    await tester.pump();
    expect(tester.widget<FilledButton>(find.byKey(const Key('suggest-go'))).onPressed, isNull);

    await reference.replaceAll(ReferenceData(serverTime: DateTime.utc(2026), households: const [], persons: const [], products: const []));
    await tester.tap(find.byKey(const Key('suggest-meal-3')));
    await tester.pump();
    await suggest(tester);
    expect(find.textContaining('Sync once'), findsOneWidget);
    await unmountAll(tester);
  });
}

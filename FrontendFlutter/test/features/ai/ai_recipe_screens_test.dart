import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:recipes_flutter/core/api/api_exceptions.dart';
import 'package:recipes_flutter/features/ai/api/ai_models.dart';
import 'package:recipes_flutter/features/ai/providers/ai_providers.dart';
import 'package:recipes_flutter/features/ai/screens/import_recipe_screen.dart';
import 'package:recipes_flutter/features/recipes/screens/recipe_detail_screen.dart';

import '../../support/edit_harness.dart';
import '../../support/fake_ai.dart';
import '../../support/recipe_fixtures.dart';

void main() {
  late EditHarness h;
  late FakeAiApi ai;

  setUp(() async {
    h = EditHarness.create();
    ai = FakeAiApi();
    await h.repo.applyPull(upserts: [recipeDto(id: 'r1', name: 'Soup', ingredients: ['Butter'])], removeIds: {});
  });
  tearDown(() => h.dispose());

  List<Override> overrides() => [...h.overrides, aiApiProvider.overrideWithValue(ai)];

  final routes = [
    GoRoute(path: '/recipes', builder: (_, _) => const Scaffold(body: Text('recipes page'))),
    GoRoute(path: '/recipes/import', builder: (_, _) => const ImportRecipeScreen()),
    GoRoute(path: '/recipes/:id', builder: (_, s) => RecipeDetailScreen(recipeId: s.pathParameters['id']!)),
  ];

  Future<void> open(WidgetTester tester, String location, {String locale = 'en'}) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpRouted(tester, routes, location, overrides(), locale: locale);
  }

  const imported = ImportedRecipe(
    title: 'Pancakes',
    servings: 4,
    ingredients: [
      ImportedIngredient(name: 'Flour', quantity: 200, unit: 'g'),
      ImportedIngredient(name: 'Salt'),
    ],
    steps: ['Mix', 'Fry'],
    needsReview: true,
  );

  group('substitutions', () {
    testWidgets('asking lists the substitutes and using one renames the ingredient, keeping quantity and unit', (tester) async {
      ai.substitution = const SubstitutionSuggestion(
        substitutes: [Substitute(name: 'Olive oil', reason: 'Dairy-free', quantityAdjustment: 'Use 3/4 as much')],
        needsReview: false,
      );
      await open(tester, '/recipes/r1');
      expect(ai.asked, isEmpty, reason: 'nothing is asked until the user taps');

      await tester.tap(find.byKey(const Key('ingredient-substitute-r1-i0')));
      await tester.pumpAndSettle();

      expect(ai.asked, ['sub:Butter|Soup|null']);
      expect(find.text('Dairy-free\nUse 3/4 as much'), findsOneWidget);

      await tester.tap(find.byKey(const Key('substitute-use-Olive oil')));
      await tester.pumpAndSettle();

      expect(find.textContaining('Olive oil — 1 pcs'), findsOneWidget);
      expect((await h.outbox.all()).any((c) => c.payload['name'] == 'Olive oil'), isTrue);
      await unmountAll(tester);
    });

    testWidgets('closing without choosing changes nothing; a failure shows one plain line', (tester) async {
      ai.error = const NetworkException();
      await open(tester, '/recipes/r1');

      await tester.tap(find.byKey(const Key('ingredient-substitute-r1-i0')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('substitutes-error')), findsOneWidget);
      expect(find.text('Cannot reach the server. Check your connection.'), findsOneWidget);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      expect(await h.outbox.all(), isEmpty);
      await unmountAll(tester);
    });
  });

  group('import a recipe', () {
    testWidgets('pasted text is read, shown for review, and only Create makes the recipe (offline-first)', (tester) async {
      ai.imported = imported;
      await open(tester, '/recipes/import');

      await tester.enterText(find.byKey(const Key('import-text')), 'Pancakes: flour, salt. Mix, fry.');
      await tester.tap(find.byKey(const Key('import-read')));
      await tester.pumpAndSettle();

      expect(ai.asked, ['text:Pancakes: flour, salt. Mix, fry.']);
      expect(find.text('Pancakes'), findsOneWidget);
      expect(find.text('• 200.0 g Flour'), findsOneWidget);
      expect(find.text('• Salt'), findsOneWidget);
      expect(find.text('2. Fry'), findsOneWidget);
      expect(find.textContaining('not sure'), findsOneWidget);
      expect((await h.repo.watchAll().first).where((r) => r.recipe.name == 'Pancakes'), isEmpty, reason: 'not created yet');

      await tester.tap(find.byKey(const Key('import-create')));
      await tester.pumpAndSettle();

      final detail = (await h.repo.watchAll().first).firstWhere((r) => r.recipe.name == 'Pancakes');
      final queued = await h.outbox.all();
      expect(queued.where((c) => c.payload['name'] == 'Flour' && c.payload['quantity'] == 200).length, 1);
      expect(queued.where((c) => c.payload['name'] == 'Salt' && c.payload['quantity'] == 1).length, 1, reason: 'no amount means 1');
      expect(queued.where((c) => c.payload['instruction'] == 'Mix').length, 1);
      expect(h.scheduler.edits, 1);
      expect(detail.ingredientNames, containsAll(['Flour', 'Salt']));
      await unmountAll(tester);
    });

    testWidgets('an address wins over text and goes to the URL import', (tester) async {
      ai.imported = imported;
      await open(tester, '/recipes/import');

      await tester.enterText(find.byKey(const Key('import-url')), 'https://example.com/pancakes');
      await tester.tap(find.byKey(const Key('import-read')));
      await tester.pumpAndSettle();

      expect(ai.asked, ['url:https://example.com/pancakes']);
      await unmountAll(tester);
    });

    testWidgets('with nothing typed it makes no call; with an empty result it says nothing could be read', (tester) async {
      await open(tester, '/recipes/import');
      await tester.tap(find.byKey(const Key('import-read')));
      await tester.pumpAndSettle();
      expect(ai.asked, isEmpty);

      ai.imported = const ImportedRecipe(ingredients: [], steps: [], needsReview: true);
      await tester.enterText(find.byKey(const Key('import-text')), 'blah');
      await tester.tap(find.byKey(const Key('import-read')));
      await tester.pumpAndSettle();

      expect(find.text('Nothing could be read from that.'), findsOneWidget);
      expect(find.byKey(const Key('import-create')), findsNothing);
      await unmountAll(tester);
    });

    testWidgets('offline shows one plain line and creates nothing', (tester) async {
      ai.error = const NetworkException();
      await open(tester, '/recipes/import');

      await tester.enterText(find.byKey(const Key('import-text')), 'something');
      await tester.tap(find.byKey(const Key('import-read')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('import-error')), findsOneWidget);
      expect(find.text('Cannot reach the server. Check your connection.'), findsOneWidget);
      await unmountAll(tester);
    });
  });
}

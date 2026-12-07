import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:recipes_flutter/core/api/api_exceptions.dart';
import 'package:recipes_flutter/features/ai/api/ai_models.dart';
import 'package:recipes_flutter/features/ai/providers/ai_providers.dart';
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
    await h.repo.applyPull(upserts: [recipeDto(id: 'r1', name: 'Soup')], removeIds: {});
  });
  tearDown(() => h.dispose());

  final routes = [GoRoute(path: '/recipes/:id', builder: (_, s) => RecipeDetailScreen(recipeId: s.pathParameters['id']!))];

  Future<void> open(WidgetTester tester, {String locale = 'en'}) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpRouted(tester, routes, '/recipes/r1', <Override>[...h.overrides, aiApiProvider.overrideWithValue(ai)], locale: locale);
  }

  Future<void> choose(WidgetTester tester, String key) async {
    await tester.tap(find.byKey(const Key('recipe-ai-tools')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key(key)));
    await tester.pumpAndSettle();
  }

  testWidgets('opening the recipe makes no AI call; critique shows the summary and each dimension', (tester) async {
    ai.critiqueResult = const RecipeCritique(
      summary: 'A solid soup.',
      dimensions: [CritiqueDimension(dimension: 'Flavour', rating: 4, rationale: 'Well seasoned', suggestions: ['Add lemon'])],
      needsReview: false,
    );
    await open(tester);
    expect(ai.asked, isEmpty);

    await choose(tester, 'ai-critique');

    expect(ai.asked, ['critique:r1']);
    expect(find.text('A solid soup.'), findsOneWidget);
    expect(find.text('Flavour: 4/5'), findsOneWidget);
    expect(find.text('• Add lemon'), findsOneWidget);
    await unmountAll(tester);
  });

  testWidgets('nutrition shows the totals', (tester) async {
    ai.nutritionResult = const RecipeNutrition(calories: 1234.5, proteinG: 40, carbG: 150, fatG: 30, fiberG: 12);
    await open(tester);

    await choose(tester, 'ai-nutrition');

    expect(find.text('Calories: 1,234.5'), findsOneWidget);
    expect(find.text('Protein: 40 g'), findsOneWidget);
    await unmountAll(tester);
  });

  testWidgets('scaling asks for the servings, then lists the new amounts', (tester) async {
    ai.scaled = const ScaledRecipe(toServings: 8, ingredients: [ScaledIngredient(name: 'Flour', quantity: 400, unit: 'g')]);
    await open(tester);

    await choose(tester, 'ai-scale');
    await tester.enterText(find.byKey(const Key('scale-from')), '4');
    await tester.enterText(find.byKey(const Key('scale-to')), '8');
    await tester.tap(find.byKey(const Key('scale-go')));
    await tester.pumpAndSettle();

    expect(ai.asked, ['scale:r1:4>8']);
    expect(find.text('For 8 servings:'), findsOneWidget);
    expect(find.text('• 400 g Flour'), findsOneWidget);
    await unmountAll(tester);
  });

  testWidgets('a bad servings number is not sent; a failure shows one plain line', (tester) async {
    ai.error = const NetworkException();
    await open(tester);

    await choose(tester, 'ai-scale');
    await tester.enterText(find.byKey(const Key('scale-to')), '0');
    await tester.tap(find.byKey(const Key('scale-go')));
    await tester.pumpAndSettle();
    expect(ai.asked, isEmpty);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    await choose(tester, 'ai-critique');
    expect(find.text('Cannot reach the server. Check your connection.'), findsOneWidget);
    await unmountAll(tester);
  });
}

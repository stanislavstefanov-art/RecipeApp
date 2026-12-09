import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:recipes_flutter/core/sync/outbox/outbox_command.dart';
import 'package:recipes_flutter/features/recipes/screens/new_recipe_screen.dart';
import 'package:recipes_flutter/features/recipes/screens/recipe_detail_screen.dart';
import 'package:recipes_flutter/features/recipes/screens/recipe_list_screen.dart';

import '../../../support/edit_harness.dart';
import '../../../support/recipe_fixtures.dart';

void main() {
  late EditHarness h;

  setUp(() async {
    h = EditHarness.create();
    await h.repo.applyPull(upserts: [
      recipeDto(id: 'r1', name: 'Soup', ingredients: ['Salt'], steps: ['Chop', 'Boil']),
    ], removeIds: {});
  });
  tearDown(() => h.dispose());

  final routes = [
    GoRoute(
      path: '/recipes',
      builder: (_, _) => const RecipeListScreen(),
      routes: [
        GoRoute(path: 'new', builder: (_, _) => const NewRecipeScreen()),
        GoRoute(path: ':id', builder: (_, s) => RecipeDetailScreen(recipeId: s.pathParameters['id']!)),
      ],
    ),
    GoRoute(path: '/conflicts', builder: (_, _) => const Scaffold(body: Text('conflicts page'))),
    GoRoute(path: '/settings', builder: (_, _) => const Scaffold(body: Text('settings page'))),
  ];

  Future<void> tapRate(WidgetTester tester, int stars) async {
    final star = find.byKey(Key('rate-$stars'));
    await tester.scrollUntilVisible(star, 300, scrollable: find.byType(Scrollable).first);
    await tester.tap(star);
    await tester.pumpAndSettle();
  }

  Future<void> openDetail(WidgetTester tester) => pumpRouted(tester, routes, '/recipes/r1', h.overrides);

  group('new recipe', () {
    testWidgets('creates locally, queues it, and opens the new recipe', (tester) async {
      await pumpRouted(tester, routes, '/recipes', h.overrides);
      await tester.tap(find.byKey(const Key('recipes-fab')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('new-recipe-fab')));
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const Key('new-recipe-name')), 'Offline stew');
      await tester.tap(find.byKey(const Key('new-recipe-create')));
      await tester.pumpAndSettle();

      final queued = (await h.outbox.all()).single;
      expect(queued.type, OutboxType.createRecipe);
      expect(queued.payload['name'], 'Offline stew');
      expect(queued.payload['householdId'], 'h1');
      expect(find.text('Offline stew'), findsWidgets);
      expect(h.scheduler.edits, 1);

      await unmountAll(tester);
    });

    testWidgets('an empty name is refused', (tester) async {
      await pumpRouted(tester, routes, '/recipes/new', h.overrides);

      await tester.tap(find.byKey(const Key('new-recipe-create')));
      await tester.pump();

      expect(find.text('This field is required.'), findsOneWidget);
      expect(await h.outbox.all(), isEmpty);

      await unmountAll(tester);
    });

    testWidgets('without a known household it asks the user to sync first', (tester) async {
      await h.repo.applyPull(upserts: [], removeIds: {'r1'});

      await pumpRouted(tester, routes, '/recipes/new', h.overrides);
      await tester.enterText(find.byKey(const Key('new-recipe-name')), 'Stew');
      await tester.tap(find.byKey(const Key('new-recipe-create')));
      await tester.pumpAndSettle();

      expect(find.textContaining('Sync once'), findsOneWidget);
      expect(await h.outbox.all(), isEmpty);

      await unmountAll(tester);
    });
  });

  group('editing a recipe', () {
    testWidgets('rename: dialog → local update → queued with the name it saw', (tester) async {
      await openDetail(tester);

      await tester.tap(find.byKey(const Key('rename-recipe')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('dialog-text')), 'Better soup');
      await tester.tap(find.byKey(const Key('dialog-save')));
      await tester.pumpAndSettle();

      expect(find.text('Better soup'), findsWidgets);
      final c = (await h.outbox.all()).single;
      expect(c.type, OutboxType.rename);
      expect(c.payload, {'name': 'Better soup', 'expectedName': 'Soup'});

      await unmountAll(tester);
    });

    testWidgets('origin can only be changed to Home or Borrowed (the server refuses Bought)', (tester) async {
      await openDetail(tester);

      await tester.tap(find.byKey(const Key('chip-origin')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('option-1')), findsOneWidget);
      expect(find.byKey(const Key('option-2')), findsOneWidget);
      expect(find.byKey(const Key('option-3')), findsNothing);

      await tester.tap(find.byKey(const Key('option-2')));
      await tester.pumpAndSettle();
      expect((await h.outbox.all()).single.payload, {'value': 2, 'expected': 1});

      await unmountAll(tester);
    });

    testWidgets('choosing a type through the chip queues setType', (tester) async {
      await openDetail(tester);

      await tester.tap(find.byKey(const Key('chip-type')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('option-2')));
      await tester.pumpAndSettle();

      expect(find.textContaining('Salad'), findsOneWidget);
      expect((await h.outbox.all()).single.payload, {'value': 2, 'expected': 1});

      await unmountAll(tester);
    });

    testWidgets('clearing the difficulty through the chip queues a null value', (tester) async {
      await openDetail(tester);

      await tester.tap(find.byKey(const Key('chip-difficulty')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('option-null')));
      await tester.pumpAndSettle();

      expect((await h.outbox.all()).single.payload, {'value': null, 'expected': 1});

      await unmountAll(tester);
    });

    testWidgets('suitable meal types: multi-select dialog', (tester) async {
      await openDetail(tester);

      await tester.tap(find.byKey(const Key('chip-mealtypes')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('option-1'))); // add Breakfast to the existing Dinner
      await tester.tap(find.byKey(const Key('dialog-save')));
      await tester.pumpAndSettle();

      expect((await h.outbox.all()).single.payload, {'value': [1, 3], 'expected': [3]});

      await unmountAll(tester);
    });

    testWidgets('add ingredient: validated dialog → appears and is queued', (tester) async {
      await openDetail(tester);

      await tester.tap(find.byKey(const Key('add-ingredient')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('dialog-save')));
      await tester.pump();
      expect(find.text('This field is required.'), findsOneWidget);

      await tester.enterText(find.byKey(const Key('ingredient-name')), 'Pepper');
      await tester.enterText(find.byKey(const Key('ingredient-quantity')), '1,5');
      await tester.enterText(find.byKey(const Key('ingredient-unit')), 'g');
      await tester.tap(find.byKey(const Key('dialog-save')));
      await tester.pumpAndSettle();

      expect(find.textContaining('Pepper'), findsOneWidget);
      final c = (await h.outbox.all()).single;
      expect(c.type, OutboxType.addIngredient);
      expect(c.payload['quantity'], 1.5);

      await unmountAll(tester);
    });

    testWidgets('edit ingredient: tapping a row queues the change with the old values', (tester) async {
      await openDetail(tester);

      await tester.tap(find.byKey(const Key('ingredient-r1-i0')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('ingredient-quantity')), '3');
      await tester.tap(find.byKey(const Key('dialog-save')));
      await tester.pumpAndSettle();

      final c = (await h.outbox.all()).single;
      expect(c.type, OutboxType.updateIngredient);
      expect(c.payload['quantity'], 3.0);
      expect(c.payload['expectedQuantity'], 1.0);

      await unmountAll(tester);
    });

    testWidgets('add step, edit step and move a step', (tester) async {
      await openDetail(tester);

      await tester.tap(find.byKey(const Key('add-step')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('dialog-text')), 'Serve');
      await tester.tap(find.byKey(const Key('dialog-save')));
      await tester.pumpAndSettle();
      // The rows have a delete button now and are taller, so the list is lazier: scroll to what is checked.
      final scrollable = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(find.text('Serve'), 300, scrollable: scrollable);
      expect(find.text('Serve'), findsOneWidget);

      await tester.scrollUntilVisible(find.byKey(const Key('step-r1-s1')), 300, scrollable: scrollable);
      await tester.tap(find.byKey(const Key('step-r1-s1')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('dialog-text')), 'Boil gently');
      await tester.tap(find.byKey(const Key('dialog-save')));
      await tester.pumpAndSettle();
      expect(find.text('Boil gently'), findsOneWidget);

      await tester.tap(find.byKey(const Key('step-up-r1-s1')));
      await tester.pumpAndSettle();

      expect((await h.outbox.all()).map((c) => c.type), [OutboxType.addStep, OutboxType.updateStep, OutboxType.moveStep]);
      final order = (await h.repo.watchDetail('r1').first)!.steps.map((s) => s.instruction).toList();
      expect(order, ['Boil gently', 'Chop', 'Serve']);

      await unmountAll(tester);
    });

    testWidgets('tapping a star rates the recipe', (tester) async {
      await openDetail(tester);

      await tapRate(tester, 4);

      final c = (await h.outbox.all()).single;
      expect(c.type, OutboxType.rate);
      expect(c.payload['stars'], 4);
      expect((await h.repo.watchDetail('r1').first)!.recipe.myRatingStars, 4);

      await unmountAll(tester);
    });

    testWidgets('every edit restarts the quiet period before a push', (tester) async {
      await openDetail(tester);

      await tapRate(tester, 5);
      await tapRate(tester, 3);

      expect(h.scheduler.edits, 2);

      await unmountAll(tester);
    });
  });

  group('list and status line', () {
    testWidgets('a recipe with queued edits shows the waiting badge and the status line counts them', (tester) async {
      await h.editor.rename('r1', 'Soup 2');
      await pumpRouted(tester, routes, '/recipes', h.overrides);

      expect(find.byKey(const Key('badge-waiting')), findsOneWidget);
      expect(find.text('1 change waiting to sync'), findsOneWidget);
      expect(find.byKey(const Key('sync-review')), findsNothing);

      await unmountAll(tester);
    });

    testWidgets('a parked edit shows the attention badge and a Review button that opens the conflicts screen', (tester) async {
      await h.editor.rename('r1', 'Soup 2');
      final c = (await h.outbox.all()).single;
      await h.outbox.park(c.id, OutboxStatus.conflict, errorMessage: 'x');
      await pumpRouted(tester, routes, '/recipes', h.overrides);

      expect(find.byKey(const Key('badge-attention')), findsOneWidget);
      expect(find.text('1 change needs your attention'), findsOneWidget);

      await tester.tap(find.byKey(const Key('sync-review')));
      await tester.pumpAndSettle();
      expect(find.text('conflicts page'), findsOneWidget);

      await unmountAll(tester);
    });
  });

  group('deleting', () {
    testWidgets('deleting the recipe asks first, then returns to the list with the delete queued', (tester) async {
      await openDetail(tester);

      await tester.tap(find.byKey(const Key('delete-recipe')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(await h.outbox.all(), isEmpty);

      await tester.tap(find.byKey(const Key('delete-recipe')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm-delete-recipe')));
      await tester.pumpAndSettle();

      expect((await h.outbox.all()).single.type, OutboxType.deleteRecipe);
      expect(find.byKey(const Key('recipes-fab')), findsOneWidget, reason: 'back on the list');
      expect(find.text('Soup'), findsNothing);
      expect(h.scheduler.edits, 1);

      await unmountAll(tester);
    });

    testWidgets('the ingredient and step trash buttons remove them and queue the removals', (tester) async {
      await openDetail(tester);

      await tester.tap(find.byKey(const Key('ingredient-remove-r1-i0')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('step-remove-r1-s0')));
      await tester.pumpAndSettle();

      expect(find.textContaining('Salt'), findsNothing);
      expect(find.text('Chop'), findsNothing);
      expect(find.text('Boil'), findsOneWidget);
      expect((await h.outbox.all()).map((c) => c.type), [OutboxType.removeIngredient, OutboxType.removeStep]);

      await unmountAll(tester);
    });

    testWidgets('"Remove my rating" appears only while I have rated, and clears it', (tester) async {
      await openDetail(tester);
      final button = find.byKey(const Key('rating-remove'));
      await tester.scrollUntilVisible(button, 300, scrollable: find.byType(Scrollable).first);
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();

      await tester.tap(button);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('rating-remove')), findsNothing);
      expect((await h.outbox.all()).single.type, OutboxType.deleteRating);

      await unmountAll(tester);
    });
  });
}

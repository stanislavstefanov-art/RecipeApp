import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:recipes_flutter/core/sync/outbox/outbox_command.dart';
import 'package:recipes_flutter/features/recipes/screens/new_recipe_screen.dart';
import 'package:recipes_flutter/features/recipes/screens/recipe_detail_screen.dart';

import '../../support/edit_harness.dart';
import '../../support/fake_voice.dart';
import '../../support/recipe_fixtures.dart';

void main() {
  late EditHarness h;
  late FakeVoice voice;

  setUp(() async {
    h = EditHarness.create();
    voice = FakeVoice();
    await h.repo.applyPull(upserts: [recipeDto(id: 'r1', name: 'Soup', ingredients: ['Salt'], steps: ['Boil'])], removeIds: {});
  });
  tearDown(() => h.dispose());

  final routes = [
    GoRoute(
      path: '/recipes',
      builder: (_, _) => const Scaffold(),
      routes: [
        GoRoute(path: 'new', builder: (_, _) => const NewRecipeScreen()),
        GoRoute(path: ':id', builder: (_, s) => RecipeDetailScreen(recipeId: s.pathParameters['id']!)),
      ],
    ),
  ];

  Future<void> open(WidgetTester tester, String location, {String locale = 'en'}) =>
      pumpRouted(tester, routes, location, [...h.overrides, ...voice.overrides], locale: locale);

  Future<void> dictate(WidgetTester tester, String phrase, {String tooltip = 'Dictate'}) async {
    await tester.tap(find.byTooltip(tooltip));
    await tester.pump();
    await tester.pump();
    voice.input.emit(phrase);
    await tester.pumpAndSettle();
  }

  testWidgets('dictating a step fills the field verbatim and saves nothing by itself', (tester) async {
    await open(tester, '/recipes/r1');
    await tester.tap(find.byKey(const Key('add-step')));
    await tester.pumpAndSettle();

    await dictate(tester, 'Add the carrots and stir');

    expect(tester.widget<TextField>(find.byKey(const Key('dialog-text'))).controller!.text, 'Add the carrots and stir');
    expect(await h.outbox.all(), isEmpty, reason: 'voice never saves; the owner taps Save');
    expect(voice.input.lastLanguage?.recognizerTag, 'en_US');

    await tester.tap(find.byKey(const Key('dialog-save')));
    await tester.pumpAndSettle();
    expect((await h.outbox.all()).single.type, OutboxType.addStep);
    await unmountAll(tester);
  });

  testWidgets('dictation appends to what is already typed', (tester) async {
    await open(tester, '/recipes/r1');
    await tester.tap(find.byKey(const Key('add-step')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('dialog-text')), 'Boil water ');

    await dictate(tester, 'then add salt');

    expect(tester.widget<TextField>(find.byKey(const Key('dialog-text'))).controller!.text, 'Boil water then add salt');
    await unmountAll(tester);
  });

  testWidgets('the ingredient name can be dictated', (tester) async {
    await open(tester, '/recipes/r1');
    await tester.tap(find.byKey(const Key('add-ingredient')));
    await tester.pumpAndSettle();

    await dictate(tester, 'carrots');

    expect(tester.widget<TextFormField>(find.byKey(const Key('ingredient-name'))).controller!.text, 'carrots');
    await unmountAll(tester);
  });

  testWidgets('the new recipe name can be dictated, in Bulgarian too', (tester) async {
    await open(tester, '/recipes/new', locale: 'bg');

    await dictate(tester, 'Крем супа', tooltip: 'Диктувай');

    expect(tester.widget<TextFormField>(find.byKey(const Key('new-recipe-name'))).controller!.text, 'Крем супа');
    expect(voice.input.lastLanguage?.recognizerTag, 'bg_BG');
    await unmountAll(tester);
  });

  testWidgets('silence or Cancel leaves the field alone', (tester) async {
    await open(tester, '/recipes/r1');
    await tester.tap(find.byKey(const Key('add-step')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('dialog-text')), 'Keep me');

    await dictate(tester, '  ');
    expect(tester.widget<TextField>(find.byKey(const Key('dialog-text'))).controller!.text, 'Keep me');

    await tester.tap(find.byTooltip('Dictate'));
    await tester.pump();
    await tester.pump();
    await tester.tap(find.byKey(const Key('listening-cancel')));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(find.byKey(const Key('dialog-text'))).controller!.text, 'Keep me');
    await unmountAll(tester);
  });

  testWidgets('a denied microphone gives one plain line and typing still works', (tester) async {
    voice.input.available = false;
    await open(tester, '/recipes/r1');
    await tester.tap(find.byKey(const Key('add-step')));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Dictate'));
    await tester.pumpAndSettle();
    expect(find.text("Voice input isn't available right now."), findsOneWidget);

    await tester.enterText(find.byKey(const Key('dialog-text')), 'Typed instead');
    await tester.tap(find.byKey(const Key('dialog-save')));
    await tester.pumpAndSettle();
    expect((await h.outbox.all()).single.type, OutboxType.addStep);
    await unmountAll(tester);
  });
}

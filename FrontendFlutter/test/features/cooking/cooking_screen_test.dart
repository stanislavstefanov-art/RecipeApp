import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:recipes_flutter/core/settings/settings_providers.dart';
import 'package:recipes_flutter/features/cooking/screens/cooking_screen.dart';
import 'package:recipes_flutter/features/recipes/screens/recipe_detail_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/edit_harness.dart';
import '../../support/fake_voice.dart';
import '../../support/recipe_fixtures.dart';

void main() {
  late EditHarness h;
  late FakeVoice voice;
  late SharedPreferences prefs;

  Future<void> seed({List<String> steps = const ['Chop the onion', 'Fry it', 'Serve'], String id = 'r1'}) =>
      h.repo.applyPull(upserts: [recipeDto(id: id, name: 'Soup', ingredients: ['Onion', 'Oil'], steps: steps)], removeIds: {});

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    h = EditHarness.create();
    voice = FakeVoice();
  });
  tearDown(() => h.dispose());

  final routes = [
    GoRoute(
      path: '/recipes/:id',
      builder: (_, s) => RecipeDetailScreen(recipeId: s.pathParameters['id']!),
      routes: [GoRoute(path: 'cook', builder: (_, s) => CookingScreen(recipeId: s.pathParameters['id']!))],
    ),
  ];

  Future<GoRouter> open(WidgetTester tester, {String locale = 'en', String start = '/recipes/r1/cook'}) =>
      pumpRouted(tester, routes, start, [...h.overrides, ...voice.overrides, sharedPreferencesProvider.overrideWithValue(prefs)],
          locale: locale);

  Future<void> tapMicAndSay(WidgetTester tester, String phrase) async {
    await tester.tap(find.byKey(const Key('cook-mic')));
    await tester.pump(); // dialog appears
    await tester.pump(); // post-frame: listening starts
    expect(voice.input.isListening, isTrue);
    voice.input.emit(phrase);
    await tester.pumpAndSettle();
  }

  String stepLabel(WidgetTester tester) => tester.widget<Text>(find.byKey(const Key('cook-step-label'))).data!;

  group('screen', () {
    testWidgets('shows the first step, keeps the screen on, and is quiet', (tester) async {
      await seed();
      await open(tester);

      expect(find.byKey(const Key('cook-step-text')), findsOneWidget);
      expect(find.text('Chop the onion'), findsOneWidget);
      expect(stepLabel(tester), 'Step 1 of 3');
      expect(voice.awake.on, isTrue);
      expect(voice.output.spoken, isEmpty, reason: 'quiet by default (V0.4)');
      expect(find.byKey(const Key('cook-back')), findsOneWidget);
      expect(tester.widget<OutlinedButton>(find.byKey(const Key('cook-back'))).onPressed, isNull);

      await unmountAll(tester);
    });

    testWidgets('Next and Back move through the steps without speaking; Finish closes', (tester) async {
      await seed();
      final router = await open(tester, start: '/recipes/r1');
      router.push('/recipes/r1/cook');
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('cook-next')));
      await tester.pumpAndSettle();
      expect(find.text('Fry it'), findsOneWidget);
      expect(stepLabel(tester), 'Step 2 of 3');

      await tester.tap(find.byKey(const Key('cook-back')));
      await tester.pumpAndSettle();
      expect(find.text('Chop the onion'), findsOneWidget);

      await tester.tap(find.byKey(const Key('cook-next')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('cook-next')));
      await tester.pumpAndSettle();
      expect(find.text('Serve'), findsOneWidget);
      expect(find.byKey(const Key('cook-next')), findsNothing);
      expect(voice.output.spoken, isEmpty);

      await tester.tap(find.byKey(const Key('cook-finish')));
      await tester.pumpAndSettle();
      expect(find.text('I cooked this'), findsOneWidget, reason: 'Finish offers to log it');
      await tester.tap(find.byKey(const Key('cooked-skip')));
      await tester.pumpAndSettle();
      expect(await h.cookingLogOutbox.all(), isEmpty, reason: 'Not now logs nothing');
      expect(find.byKey(const Key('cook-step-text')), findsNothing, reason: 'back on the recipe screen');
      expect(voice.awake.on, isFalse, reason: 'screen released when cooking mode closes');

      await unmountAll(tester);
    });

    testWidgets('a recipe without steps says so', (tester) async {
      await seed(steps: const []);
      await open(tester);

      expect(find.text('This recipe has no steps yet.'), findsOneWidget);
      await unmountAll(tester);
    });

    testWidgets('a missing recipe shows the not-found line', (tester) async {
      await open(tester, start: '/recipes/nope/cook');
      expect(find.text('This recipe is no longer available.'), findsOneWidget);
      await unmountAll(tester);
    });

    testWidgets('the ingredients button opens the ingredient list', (tester) async {
      await seed();
      await open(tester);

      await tester.tap(find.byKey(const Key('cook-ingredients')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('cook-ingredients-sheet')), findsOneWidget);
      expect(find.textContaining('Onion'), findsOneWidget);
      expect(find.textContaining('Oil'), findsOneWidget);
      await unmountAll(tester);
    });

    testWidgets('the position is clamped when a sync removes steps', (tester) async {
      await seed();
      await open(tester);
      await tester.tap(find.byKey(const Key('cook-next')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('cook-next')));
      await tester.pumpAndSettle();
      expect(stepLabel(tester), 'Step 3 of 3');

      await seed(steps: const ['Only one']);
      await tester.pumpAndSettle();

      expect(stepLabel(tester), 'Step 1 of 1');
      expect(find.text('Only one'), findsOneWidget);
      await unmountAll(tester);
    });

    testWidgets('renders in Bulgarian', (tester) async {
      await seed();
      await open(tester, locale: 'bg');

      expect(find.text('Стъпка 1 от 3'), findsOneWidget);
      expect(find.text('Напред'), findsOneWidget);
      expect(find.text('Назад'), findsOneWidget);
      await unmountAll(tester);
    });
  });

  group('read aloud', () {
    testWidgets('the speaker reads the step in the UI language; tapping again stops', (tester) async {
      await seed();
      await open(tester);

      await tester.tap(find.byKey(const Key('cook-speak')));
      await tester.pump();
      expect(voice.output.spoken, ['Step 1 of 3: Chop the onion']);
      expect(voice.output.languages.single.ttsTag, 'en-US');
      expect(find.byIcon(Icons.stop), findsOneWidget);

      await tester.tap(find.byKey(const Key('cook-speak')));
      await tester.pump();
      expect(voice.output.speaking.value, isFalse);
      expect(find.byIcon(Icons.volume_up), findsOneWidget);
      await unmountAll(tester);
    });

    testWidgets('Bulgarian wording and voice', (tester) async {
      await seed();
      await open(tester, locale: 'bg');

      await tester.tap(find.byKey(const Key('cook-speak')));
      await tester.pump();

      expect(voice.output.spoken.single, 'Стъпка 1 от 3: Chop the onion');
      expect(voice.output.languages.single.ttsTag, 'bg-BG');
      await unmountAll(tester);
    });

    testWidgets('moving to another step stops the speech (V0.5)', (tester) async {
      await seed();
      await open(tester);
      await tester.tap(find.byKey(const Key('cook-speak')));
      await tester.pump();
      expect(voice.output.speaking.value, isTrue);

      await tester.tap(find.byKey(const Key('cook-next')));
      await tester.pumpAndSettle();

      expect(voice.output.speaking.value, isFalse);
      expect(voice.output.spoken, hasLength(1), reason: 'the setting is off, so the next step is not read');
      await unmountAll(tester);
    });

    testWidgets('leaving the screen stops the speech and releases the screen', (tester) async {
      await seed();
      await open(tester);
      await tester.tap(find.byKey(const Key('cook-speak')));
      await tester.pump();

      await unmountAll(tester);

      expect(voice.output.speaking.value, isFalse);
      expect(voice.awake.on, isFalse);
    });

    testWidgets('going to the background stops the speech', (tester) async {
      await seed();
      await open(tester);
      await tester.tap(find.byKey(const Key('cook-speak')));
      await tester.pump();

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();

      expect(voice.output.speaking.value, isFalse);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await unmountAll(tester);
    });

    testWidgets('a failing TTS shows one plain line and the screen keeps working', (tester) async {
      await seed();
      voice.output.fail = true;
      await open(tester);

      await tester.tap(find.byKey(const Key('cook-speak')));
      await tester.pump();

      expect(find.text('Could not read this aloud.'), findsOneWidget);
      await tester.tap(find.byKey(const Key('cook-next')));
      await tester.pumpAndSettle();
      expect(find.text('Fry it'), findsOneWidget);
      await unmountAll(tester);
    });

    testWidgets('with "read each step aloud" on, the first step and each step after it is read', (tester) async {
      await prefs.setBool('settings.cookingReadAloud', true);
      await seed();
      await open(tester);
      await tester.pump();

      expect(voice.output.spoken, ['Step 1 of 3: Chop the onion']);

      await tester.tap(find.byKey(const Key('cook-next')));
      await tester.pumpAndSettle();
      expect(voice.output.spoken.last, 'Step 2 of 3: Fry it');
      await unmountAll(tester);
    });
  });

  group('voice commands', () {
    testWidgets('"next" and "back" move the step; the dialog closes by itself', (tester) async {
      await seed();
      await open(tester);

      await tapMicAndSay(tester, 'next');
      expect(find.byKey(const Key('listening-dialog')), findsNothing);
      expect(stepLabel(tester), 'Step 2 of 3');
      expect(voice.input.lastLanguage?.recognizerTag, 'en_US');

      await tapMicAndSay(tester, 'Back, please');
      expect(stepLabel(tester), 'Step 1 of 3');
      await unmountAll(tester);
    });

    testWidgets('"step 3", "start over" and the Bulgarian words work', (tester) async {
      await seed();
      await open(tester, locale: 'bg');

      await tapMicAndSay(tester, 'стъпка 3');
      expect(find.text('Стъпка 3 от 3'), findsOneWidget);

      await tapMicAndSay(tester, 'от началото');
      expect(find.text('Стъпка 1 от 3'), findsOneWidget);

      await tapMicAndSay(tester, 'напред');
      expect(find.text('Стъпка 2 от 3'), findsOneWidget);
      expect(voice.input.lastLanguage?.recognizerTag, 'bg_BG');
      await unmountAll(tester);
    });

    testWidgets('"repeat" reads the current step; "stop" silences it', (tester) async {
      await seed();
      await open(tester);

      await tapMicAndSay(tester, 'repeat');
      expect(voice.output.spoken, ['Step 1 of 3: Chop the onion']);
      expect(voice.output.speaking.value, isTrue);

      await tapMicAndSay(tester, 'stop');
      expect(voice.output.speaking.value, isFalse);
      await unmountAll(tester);
    });

    testWidgets('"ingredients" opens the ingredient list', (tester) async {
      await seed();
      await open(tester);

      await tapMicAndSay(tester, 'show ingredients');
      expect(find.byKey(const Key('cook-ingredients-sheet')), findsOneWidget);
      await unmountAll(tester);
    });

    testWidgets('starting to listen silences the phone first', (tester) async {
      await seed();
      await open(tester);
      await tester.tap(find.byKey(const Key('cook-speak')));
      await tester.pump();
      expect(voice.output.speaking.value, isTrue);

      await tester.tap(find.byKey(const Key('cook-mic')));
      await tester.pump();
      await tester.pump();

      expect(voice.output.speaking.value, isFalse);
      voice.input.emit('');
      await tester.pumpAndSettle();
      await unmountAll(tester);
    });

    testWidgets('an unknown phrase, an out-of-range step and silence give the plain line', (tester) async {
      await seed();
      await open(tester);

      await tapMicAndSay(tester, 'make it spicy');
      expect(find.text("Sorry, I didn't understand that command"), findsOneWidget);
      expect(stepLabel(tester), 'Step 1 of 3');

      await tapMicAndSay(tester, 'step 9');
      expect(find.text("Sorry, I didn't understand that command"), findsOneWidget);
      expect(stepLabel(tester), 'Step 1 of 3');

      await tapMicAndSay(tester, '');
      expect(find.text("Sorry, I didn't understand that command"), findsOneWidget);
      await unmountAll(tester);
    });

    testWidgets('"next" on the last step and "back" on the first change nothing', (tester) async {
      await seed(steps: const ['Only']);
      await open(tester);

      await tapMicAndSay(tester, 'next');
      await tapMicAndSay(tester, 'back');

      expect(stepLabel(tester), 'Step 1 of 1');
      expect(find.text("Sorry, I didn't understand that command"), findsNothing);
      await unmountAll(tester);
    });

    testWidgets('partial text shows while listening; Cancel discards without changing anything', (tester) async {
      await seed();
      await open(tester);

      await tester.tap(find.byKey(const Key('cook-mic')));
      await tester.pump();
      await tester.pump();
      voice.input.emit('ne', isFinal: false);
      await tester.pump();
      expect(find.byKey(const Key('listening-dialog')), findsOneWidget);
      expect(find.text('ne'), findsOneWidget);

      await tester.tap(find.byKey(const Key('listening-cancel')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('listening-dialog')), findsNothing);
      expect(voice.input.cancels, greaterThanOrEqualTo(1));
      expect(stepLabel(tester), 'Step 1 of 3');
      await unmountAll(tester);
    });

    testWidgets('a denied microphone shows one plain line and the buttons still work', (tester) async {
      await seed();
      voice.input.available = false;
      await open(tester);

      await tester.tap(find.byKey(const Key('cook-mic')));
      await tester.pumpAndSettle();

      expect(find.text("Voice input isn't available right now."), findsOneWidget);
      expect(find.byKey(const Key('listening-dialog')), findsNothing);
      await tester.tap(find.byKey(const Key('cook-next')));
      await tester.pumpAndSettle();
      expect(stepLabel(tester), 'Step 2 of 3');
      await unmountAll(tester);
    });
  });

  testWidgets('the recipe screen offers Cook only when there are steps, and it opens cooking mode', (tester) async {
    await seed();
    await open(tester, start: '/recipes/r1');

    await tester.tap(find.byKey(const Key('cook-recipe')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('cook-step-text')), findsOneWidget);
    await unmountAll(tester);

    await h.repo.applyPull(upserts: [recipeDto(id: 'r2', name: 'Empty', steps: const [])], removeIds: {});
    await open(tester, start: '/recipes/r2');
    expect(find.byKey(const Key('cook-recipe')), findsNothing);
    await unmountAll(tester);
  });
}

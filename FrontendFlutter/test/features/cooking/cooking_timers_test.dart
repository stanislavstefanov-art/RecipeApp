import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:recipes_flutter/core/settings/settings_providers.dart';
import 'package:recipes_flutter/features/cooking/logic/cooking_timers.dart';
import 'package:recipes_flutter/features/cooking/screens/cooking_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/edit_harness.dart';
import '../../support/fake_voice.dart';
import '../../support/recipe_fixtures.dart';

void main() {
  group('durationsIn', () {
    test('finds minutes, hours and seconds in English and Bulgarian', () {
      expect(durationsIn('Simmer for 10 minutes.'), [const Duration(minutes: 10)]);
      expect(durationsIn('Печете 25 мин.'), [const Duration(minutes: 25)]);
      expect(durationsIn('Bake 1.5 hours'), [const Duration(minutes: 90)]);
      expect(durationsIn('Оставете 2 часа'), [const Duration(hours: 2)]);
      expect(durationsIn('Rest 30 seconds'), [const Duration(seconds: 30)]);
      expect(durationsIn('Разбъркайте 45 сек'), [const Duration(seconds: 45)]);
    });

    test('a range gives its upper end', () {
      expect(durationsIn('Fry 10-15 minutes'), [const Duration(minutes: 15)]);
      expect(durationsIn('Печете 20 – 25 мин'), [const Duration(minutes: 25)]);
    });

    test('several times come in order, without repeats, at most three', () {
      expect(durationsIn('Boil 5 min, then rest 10 min, then 5 min more, then 1 hour, then 7 min'),
          [const Duration(minutes: 5), const Duration(minutes: 10), const Duration(hours: 1)]);
    });

    test('things that are not a time are ignored', () {
      expect(durationsIn('Chop 3 onions and add 250 g flour'), isEmpty);
      expect(durationsIn('Use a 20 cm tin; the minimum is fine'), isEmpty);
      expect(durationsIn('Add 2 mins'), [const Duration(minutes: 2)]);
      expect(durationsIn(''), isEmpty);
    });
  });

  group('CookingTimers', () {
    late DateTime now;
    late CookingTimers timers;
    late List<CookingTimer> finished;

    setUp(() {
      now = DateTime(2026, 12, 8, 12);
      timers = CookingTimers(clock: () => now, autoTick: false);
      finished = [];
      timers.onFinished = finished.add;
    });
    tearDown(() => timers.dispose());

    test('counts down by the clock and tells once when a timer runs out', () {
      final id = timers.start('10 min', const Duration(minutes: 10));

      now = now.add(const Duration(minutes: 4));
      timers.tick();
      expect(timers.remaining(timers.timers.single), const Duration(minutes: 6));
      expect(finished, isEmpty);

      now = now.add(const Duration(minutes: 6));
      timers.tick();
      timers.tick();

      expect(finished.map((t) => t.id), [id]);
      expect(timers.timers.single.done, isTrue);
      expect(timers.remaining(timers.timers.single), Duration.zero);
      expect(timers.hasRunning, isFalse);
    });

    test('several timers run on their own and cancelling one leaves the rest', () {
      final a = timers.start('a', const Duration(minutes: 1));
      final b = timers.start('b', const Duration(minutes: 5));

      now = now.add(const Duration(minutes: 2));
      timers.tick();
      expect(finished.map((t) => t.id), [a]);
      expect(timers.hasRunning, isTrue);

      timers.cancel(a); // clears the finished one
      timers.cancel(b);
      expect(timers.timers, isEmpty);
      expect(timers.hasRunning, isFalse);
    });

    test('a cancelled timer never reports finishing', () {
      final id = timers.start('x', const Duration(minutes: 1));
      timers.cancel(id);

      now = now.add(const Duration(minutes: 5));
      timers.tick();

      expect(finished, isEmpty);
    });
  });

  group('cooking screen', () {
    late EditHarness h;
    late FakeVoice voice;
    late DateTime now;
    late CookingTimers timers;

    setUp(() async {
      h = EditHarness.create();
      voice = FakeVoice();
      now = DateTime(2026, 12, 8, 12);
      timers = CookingTimers(clock: () => now, autoTick: false);
      await h.repo.applyPull(
        upserts: [recipeDto(id: 'r1', name: 'Soup', steps: ['Chop the onion', 'Simmer for 10 minutes', 'Serve'])],
        removeIds: {},
      );
    });
    tearDown(() {
      timers.dispose();
      return h.dispose();
    });

    Future<void> open(WidgetTester tester) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await pumpRouted(
        tester,
        [
          GoRoute(path: '/', builder: (_, _) => const Scaffold(body: Text('home'))),
          GoRoute(path: '/cook', builder: (_, _) => CookingScreen(recipeId: 'r1', timers: timers)),
        ],
        '/cook',
        [...h.overrides, ...voice.overrides, sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      await tester.pumpAndSettle();
    }

    testWidgets('a step that mentions a time offers a one-tap timer for it', (tester) async {
      await open(tester);
      expect(find.byKey(const Key('cook-hint-600')), findsNothing);

      await tester.tap(find.byKey(const Key('cook-next')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('cook-hint-600')), findsOneWidget);
      await tester.tap(find.byKey(const Key('cook-hint-600')));
      await tester.pump();

      expect(timers.timers.single.total, const Duration(minutes: 10));
      expect(find.textContaining('10:00'), findsOneWidget);
      await unmountAll(tester);
    });

    testWidgets('the timer button starts a preset or a custom number of minutes', (tester) async {
      await open(tester);

      await tester.tap(find.byKey(const Key('cook-timer')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('timer-preset-5')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('cook-timer')));
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(find.byKey(const Key('timer-start'))).onPressed, isNull);
      await tester.enterText(find.byKey(const Key('timer-custom')), '12');
      await tester.pump();
      await tester.tap(find.byKey(const Key('timer-start')));
      await tester.pumpAndSettle();

      expect([for (final t in timers.timers) t.total.inMinutes], [5, 12]);
      await unmountAll(tester);
    });

    testWidgets('a timer that runs out turns red and says so; dismissing clears it', (tester) async {
      await open(tester);
      final id = timers.start('1 min', const Duration(minutes: 1));
      await tester.pump();

      now = now.add(const Duration(minutes: 1));
      timers.tick();
      await tester.pump(const Duration(seconds: 2)); // the buzz takes a moment before the line shows
      await tester.pumpAndSettle();

      expect(find.text('Timer finished: 1 min'), findsOneWidget);
      expect(find.textContaining('00:00'), findsOneWidget);
      await tester.tap(find.descendant(of: find.byKey(Key('timer-$id')), matching: find.byIcon(Icons.cancel)));
      await tester.pumpAndSettle();
      expect(timers.timers, isEmpty);
      await unmountAll(tester);
    });

    testWidgets('leaving with a timer running asks first, and Cancel stays on the screen', (tester) async {
      await open(tester);
      timers.start('5 min', const Duration(minutes: 5));
      await tester.pump();

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.textContaining('A timer is still running'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.byType(CookingScreen), findsOneWidget);
      await unmountAll(tester);
    });
  });
}

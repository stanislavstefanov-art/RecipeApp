import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:recipes_flutter/core/api/api_exceptions.dart';
import 'package:recipes_flutter/core/sync/outbox/outbox_command.dart';
import 'package:recipes_flutter/features/conflicts/screens/conflicts_screen.dart';

import '../../support/edit_harness.dart';
import '../../support/recipe_fixtures.dart';

Map<String, dynamic> server({String name = 'Theirs'}) => {
      'id': 'r1',
      'name': name,
      'ingredients': <Map<String, dynamic>>[],
      'steps': <Map<String, dynamic>>[],
      'averageStars': null,
      'ratingCount': 0,
      'ratings': <Map<String, dynamic>>[],
      'myRating': null,
      'imageUrl': null,
      'difficultyLevel': null,
      'recipeType': 1,
      'origin': 1,
      'mealsPerCook': 1,
      'appropriateForMealTypes': <int>[],
      'seasonality': 0,
      'updatedAt': '2026-12-06T10:00:00+00:00',
      'version': 9,
      'householdId': 'h1',
    };

void main() {
  late EditHarness h;

  setUp(() async {
    h = EditHarness.create();
    await h.repo.applyPull(upserts: [recipeDto(id: 'r1', name: 'Soup')], removeIds: {});
  });
  tearDown(() => h.dispose());

  final routes = [
    GoRoute(path: '/conflicts', builder: (_, _) => const ConflictsScreen()),
    GoRoute(path: '/recipes', builder: (_, _) => const Scaffold(body: Text('recipes page'))),
  ];

  Future<void> open(WidgetTester tester) => pumpRouted(tester, routes, '/conflicts', h.overrides);

  Future<OutboxCommand> parkRename({Map<String, dynamic>? snapshot, OutboxStatus status = OutboxStatus.conflict}) async {
    await h.editor.rename('r1', 'Mine');
    final c = (await h.outbox.all()).single;
    await h.outbox.park(c.id, status, errorCode: 'Recipe.Conflict', errorMessage: 'Server said no', snapshot: snapshot);
    return (await h.outbox.all()).single;
  }

  testWidgets('with nothing parked it says so', (tester) async {
    await open(tester);

    expect(find.byKey(const Key('conflicts-empty')), findsOneWidget);
    expect(find.text('Nothing needs your attention.'), findsOneWidget);

    await unmountAll(tester);
  });

  testWidgets('shows my change next to what the server has now', (tester) async {
    final c = await parkRename(snapshot: server(name: 'Theirs'));

    await open(tester);

    expect(find.text('Recipe: Mine'), findsOneWidget, reason: 'the local recipe already shows my rename');
    expect(find.text('Rename · Someone else changed this too'), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(Key('mine-${c.id}'))).data, 'Mine');
    expect(tester.widget<Text>(find.byKey(Key('server-${c.id}'))).data, 'Theirs');

    await unmountAll(tester);
  });

  testWidgets('Keep server drops my edit, restores their value and clears the screen', (tester) async {
    final c = await parkRename(snapshot: server(name: 'Theirs'));
    await open(tester);

    await tester.tap(find.byKey(Key('keep-server-${c.id}')));
    await tester.pumpAndSettle();

    expect(await h.outbox.all(), isEmpty);
    expect((await h.repo.watchDetail('r1').first)!.recipe.name, 'Theirs');
    expect(find.byKey(const Key('conflicts-empty')), findsOneWidget);
    expect(h.scheduler.edits, greaterThan(0));

    await unmountAll(tester);
  });

  testWidgets('Keep mine re-queues my edit against the server value', (tester) async {
    final c = await parkRename(snapshot: server(name: 'Theirs'));
    await open(tester);

    await tester.tap(find.byKey(Key('keep-mine-${c.id}')));
    await tester.pumpAndSettle();

    final again = (await h.outbox.all()).single;
    expect(again.status, OutboxStatus.pending);
    expect(again.payload, {'name': 'Mine', 'expectedName': 'Theirs'});
    expect(find.byKey(const Key('conflicts-empty')), findsOneWidget);

    await unmountAll(tester);
  });

  testWidgets('a refused edit shows the server message and can be discarded', (tester) async {
    final c = await parkRename(status: OutboxStatus.rejected);
    h.sender.server = server(name: 'Soup');
    await open(tester);

    expect(find.text('Server said no'), findsOneWidget);
    expect(find.byKey(Key('keep-mine-${c.id}')), findsNothing);

    await tester.tap(find.byKey(Key('discard-${c.id}')));
    await tester.pumpAndSettle();

    expect(await h.outbox.all(), isEmpty);
    expect((await h.repo.watchDetail('r1').first)!.recipe.name, 'Soup');

    await unmountAll(tester);
  });

  testWidgets('offline: resolving needs a connection, tells the user, and changes nothing', (tester) async {
    final c = await parkRename(); // no snapshot, so the resolver must fetch
    h.sender.fetchError = const NetworkException();
    await open(tester);

    await tester.tap(find.byKey(Key('keep-server-${c.id}')));
    await tester.pumpAndSettle();

    expect(find.text('Connect to the internet to resolve this.'), findsOneWidget);
    expect((await h.outbox.all()).single.status, OutboxStatus.conflict);
    expect((await h.repo.watchDetail('r1').first)!.recipe.name, 'Mine');

    await unmountAll(tester);
  });

  testWidgets('a stale edit says it was never confirmed', (tester) async {
    await parkRename(status: OutboxStatus.stale);

    await open(tester);

    expect(find.text('Rename · Not confirmed for 30 days'), findsOneWidget);

    await unmountAll(tester);
  });
}

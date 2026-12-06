import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:recipes_flutter/core/api/api_exceptions.dart';
import 'package:recipes_flutter/core/sync/outbox/conflict_resolver.dart';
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

  testWidgets('resolving shows no error toast even when the card is removed before the action returns', (tester) async {
    // On a real phone the database lives in a background isolate, so frames render *during* the action and the card is
    // already gone when it finishes. A resolver that keeps going after its work is done reproduces that.
    final slow = _SlowResolver(h);
    final c = await parkRename(snapshot: server(name: 'Theirs'));
    await pumpRouted(tester, routes, '/conflicts', h.overridesWith(conflictResolver: slow));

    await tester.tap(find.byKey(Key('keep-server-${c.id}')));
    // Small steps: render frames (which drop the card) while the resolver is still finishing.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 10));
    await tester.pump(const Duration(milliseconds: 10));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();

    expect(await h.outbox.all(), isEmpty);
    expect(find.byKey(const Key('conflicts-empty')), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing, reason: 'the resolve succeeded; an error toast would be wrong');
    expect(h.scheduler.edits, greaterThan(0), reason: 'the edit-sync timer must still be armed after the card is gone');

    await unmountAll(tester);
  });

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
    expect(find.byType(SnackBar), findsNothing, reason: 'a successful resolve must not show an error toast');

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
    expect(find.byType(SnackBar), findsNothing, reason: 'a successful resolve must not show an error toast');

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
    expect(find.byType(SnackBar), findsNothing, reason: 'a successful discard must not show an error toast');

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

/// Does the real work, then keeps the future pending a little longer so the screen rebuilds (and drops the card) first.
class _SlowResolver extends ConflictResolver {
  _SlowResolver(EditHarness h) : super(repository: h.repo, outbox: h.outbox, sender: h.sender);

  @override
  Future<void> keepServer(OutboxCommand command) async {
    await super.keepServer(command);
    await Future<void>.delayed(const Duration(milliseconds: 60));
  }
}
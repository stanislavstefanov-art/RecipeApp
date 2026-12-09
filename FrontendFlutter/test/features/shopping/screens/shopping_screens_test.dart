import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:recipes_flutter/core/db/app_database.dart';
import 'package:recipes_flutter/core/sync/outbox/outbox_command.dart';
import 'package:recipes_flutter/core/sync/sync_providers.dart';
import 'package:recipes_flutter/features/recipes/providers/recipe_edit_providers.dart';
import 'package:recipes_flutter/features/shopping/api/shopping_dto.dart';
import 'package:recipes_flutter/features/shopping/data/shopping_outbox.dart';
import 'package:recipes_flutter/features/shopping/data/shopping_repository.dart';
import 'package:recipes_flutter/features/shopping/providers/shopping_providers.dart';
import 'package:recipes_flutter/features/shopping/screens/shopping_list_screen.dart';
import 'package:recipes_flutter/features/shopping/screens/shopping_lists_screen.dart';

import '../../../support/edit_harness.dart';

ShoppingListDto serverList({String id = 'l1', String name = 'Weekend', List<ShoppingItemDto> items = const []}) =>
    ShoppingListDto(id: id, name: name, householdId: 'h1', updatedAt: DateTime.utc(2026, 12, 7), items: items);

const milk = ShoppingItemDto(id: 'i1', productName: 'Milk', quantity: 2, unit: 'l', isPurchased: false);
const eggs = ShoppingItemDto(id: 'i2', productName: 'Eggs', quantity: 6, unit: '', isPurchased: true);

void main() {
  late AppDatabase db;
  late ShoppingOutbox outbox;
  late ShoppingRepository repo;
  late NoopEditScheduler scheduler;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    outbox = ShoppingOutbox(db);
    repo = ShoppingRepository(db, outbox);
    scheduler = NoopEditScheduler();
  });
  tearDown(() => db.close().timeout(const Duration(seconds: 2), onTimeout: () {}));

  final routes = [
    GoRoute(path: '/recipes', builder: (_, _) => const Scaffold(body: Text('recipes page'))),
    GoRoute(
      path: '/shopping',
      builder: (_, _) => const ShoppingListsScreen(),
      routes: [GoRoute(path: ':id', builder: (_, s) => ShoppingListScreen(listId: s.pathParameters['id']!))],
    ),
  ];

  List<Override> overrides({String? household = 'h1'}) => [
        shoppingRepositoryProvider.overrideWithValue(repo),
        shoppingOutboxProvider.overrideWithValue(outbox),
        editSyncSchedulerProvider.overrideWithValue(scheduler),
        shoppingHouseholdProvider.overrideWithValue(() async => household),
        syncControllerProvider.overrideWith(FakeSyncController.new),
        outboxCountsProvider.overrideWith((ref) => Stream.value(const OutboxCounts(pending: 0, parked: 0))),
      ];

  Future<void> open(WidgetTester tester, String location, {String locale = 'en', String? household = 'h1'}) =>
      pumpRouted(tester, routes, location, overrides(household: household), locale: locale);

  group('lists screen', () {
    testWidgets('shows the empty state, then a list created offline appears and opens', (tester) async {
      await open(tester, '/shopping');
      expect(find.text('No shopping lists yet'), findsOneWidget);

      await tester.tap(find.byKey(const Key('new-list-fab')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('dialog-text')), 'Party');
      await tester.tap(find.byKey(const Key('dialog-save')));
      await tester.pumpAndSettle();

      expect((await outbox.all()).single.type, ShoppingCommandType.createList);
      expect(find.text('Party'), findsWidgets);
      expect(find.text('Nothing on this list yet.'), findsOneWidget, reason: 'opened the new list');
      expect(scheduler.edits, 1);
      await unmountAll(tester);
    });

    testWidgets('lists the lists with how many items are left', (tester) async {
      await repo.applyPull(upserts: [serverList(items: [milk, eggs])], removeIds: {});
      await open(tester, '/shopping');

      expect(find.text('Weekend'), findsOneWidget);
      expect(find.text('1 of 2 left'), findsOneWidget);
      await unmountAll(tester);
    });

    testWidgets('with no household known yet it asks to sync instead of creating', (tester) async {
      await open(tester, '/shopping', household: null);

      await tester.tap(find.byKey(const Key('new-list-fab')));
      await tester.pumpAndSettle();

      expect(find.textContaining('Sync once'), findsOneWidget);
      expect(await outbox.all(), isEmpty);
      await unmountAll(tester);
    });

    testWidgets('a refused change is shown and stays until dismissed', (tester) async {
      await repo.applyPull(upserts: [serverList()], removeIds: {});
      await outbox.enqueue(
        type: ShoppingCommandType.addItem,
        listId: 'l1',
        itemId: 'x',
        payload: {'name': 'Chips', 'quantity': 1, 'unit': ''},
      );
      final id = (await outbox.all()).single.id;
      await outbox.reject(id, 'Shopping list not found.');
      await open(tester, '/shopping');

      expect(find.byKey(const Key('shopping-rejected')), findsOneWidget);
      expect(find.textContaining('Chips'), findsOneWidget);
      expect(find.textContaining('Shopping list not found.'), findsOneWidget);

      await tester.tap(find.byKey(Key('dismiss-$id')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('shopping-rejected')), findsNothing);
      expect(await outbox.all(), isEmpty);
      await unmountAll(tester);
    });

    testWidgets('renders in Bulgarian', (tester) async {
      await open(tester, '/shopping', locale: 'bg');

      expect(find.text('Списъци за пазаруване'), findsOneWidget);
      expect(find.text('Още няма списъци за пазаруване'), findsOneWidget);
      await unmountAll(tester);
    });
  });

  group('list screen', () {
    setUp(() async {
      await repo.applyPull(upserts: [serverList(items: [milk, eggs])], removeIds: {});
    });

    testWidgets('shows items to buy first and bought ones crossed out', (tester) async {
      await open(tester, '/shopping/l1');

      final labels = tester.widgetList<CheckboxListTile>(find.byType(CheckboxListTile)).map((t) => (t.title as Text).data).toList();
      expect(labels, ['Milk', 'Eggs']);
      expect(find.text('2 l'), findsOneWidget);
      expect(tester.widget<Text>(find.text('Eggs')).style?.decoration, TextDecoration.lineThrough);
      await unmountAll(tester);
    });

    testWidgets('groups to buy and bought under labels and shows progress in the header', (tester) async {
      await open(tester, '/shopping/l1');

      expect(find.text('TO BUY · 1'), findsOneWidget);
      expect(find.text('BOUGHT · 1'), findsOneWidget);
      expect(find.text('1 of 2 left'), findsOneWidget);
      expect(tester.widget<LinearProgressIndicator>(find.byKey(const Key('area-progress'))).value, 0.5);
      await unmountAll(tester);
    });

    testWidgets('ticking an item marks it bought, queues it and arms the push timer', (tester) async {
      await open(tester, '/shopping/l1');

      await tester.tap(find.byKey(const Key('item-i1')));
      await tester.pumpAndSettle();

      expect((await outbox.all()).single.type, ShoppingCommandType.setPurchased);
      expect(find.byKey(const Key('shopping-waiting')), findsOneWidget);
      expect(scheduler.edits, 1);
      await unmountAll(tester);
    });

    testWidgets('adding an item queues it with a client id', (tester) async {
      await open(tester, '/shopping/l1');

      await tester.tap(find.byKey(const Key('add-item-fab')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('ingredient-name')), 'Bread');
      await tester.enterText(find.byKey(const Key('ingredient-quantity')), '1');
      await tester.tap(find.byKey(const Key('dialog-save')));
      await tester.pumpAndSettle();

      expect(find.text('Bread'), findsOneWidget);
      final queued = (await outbox.all()).single;
      expect(queued.type, ShoppingCommandType.addItem);
      expect(queued.payload['name'], 'Bread');
      expect(queued.itemId, isNotNull);
      await unmountAll(tester);
    });

    testWidgets('the remove button deletes the line and queues the removal', (tester) async {
      await open(tester, '/shopping/l1');

      await tester.tap(find.byKey(const Key('remove-i1')));
      await tester.pumpAndSettle();

      expect(find.text('Milk'), findsNothing);
      expect((await outbox.all()).single.type, ShoppingCommandType.removeItem);
      await unmountAll(tester);
    });

    testWidgets('deleting the list asks first, then goes back to the lists', (tester) async {
      await open(tester, '/shopping/l1');

      await tester.tap(find.byKey(const Key('delete-list')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(await outbox.all(), isEmpty);

      await tester.tap(find.byKey(const Key('delete-list')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm-delete-list')));
      await tester.pumpAndSettle();

      expect((await outbox.all()).single.type, ShoppingCommandType.deleteList);
      expect(find.text('No shopping lists yet'), findsOneWidget);
      await unmountAll(tester);
    });

    testWidgets('a list that is gone shows the not-found line', (tester) async {
      await open(tester, '/shopping/nope');

      expect(find.text('This list is no longer available.'), findsOneWidget);
      await unmountAll(tester);
    });
  });
}

import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:recipes_flutter/core/api/api_exceptions.dart';
import 'package:recipes_flutter/core/db/app_database.dart';
import 'package:recipes_flutter/core/sync/outbox/outbox_command.dart';
import 'package:recipes_flutter/core/sync/sync_providers.dart';
import 'package:recipes_flutter/features/ai/api/ai_models.dart';
import 'package:recipes_flutter/features/ai/providers/ai_providers.dart';
import 'package:recipes_flutter/features/expenses/api/expense_dto.dart';
import 'package:recipes_flutter/features/expenses/data/expense_outbox.dart';
import 'package:recipes_flutter/features/expenses/data/expense_repository.dart';
import 'package:recipes_flutter/features/expenses/screens/expenses_screen.dart';
import 'package:recipes_flutter/features/people/api/reference_dto.dart';
import 'package:recipes_flutter/features/people/data/reference_repository.dart';
import 'package:recipes_flutter/features/recipes/data/recipe_images.dart';
import 'package:recipes_flutter/features/recipes/providers/recipe_edit_providers.dart';
import 'package:recipes_flutter/features/shopping/api/shopping_dto.dart';
import 'package:recipes_flutter/features/shopping/data/shopping_outbox.dart';
import 'package:recipes_flutter/features/shopping/data/shopping_repository.dart';
import 'package:recipes_flutter/features/shopping/screens/shopping_list_screen.dart';

import '../../support/edit_harness.dart';
import '../../support/fake_ai.dart';

class _Picker implements ImagePickerPort {
  PickedImage? next = PickedImage(bytes: Uint8List.fromList([1]), filename: 'r.jpg', contentType: 'image/jpeg');

  @override
  Future<PickedImage?> pick(ImageOrigin origin) async => next;
}

ExpenseDto serverExpense(String id, {int cents = 1250, String date = '2026-12-01', int category = 1, String description = 'Groceries', String currency = 'EUR'}) =>
    ExpenseDto(
      id: id,
      householdId: 'h1',
      amountCents: cents,
      currency: currency,
      expenseDate: date,
      category: category,
      description: description,
      sourceType: 1,
      sourceReferenceId: null,
      createdAt: DateTime.utc(2026, 12, 1),
    );

void main() {
  late AppDatabase db;
  late ExpenseOutbox outbox;
  late ShoppingOutbox shoppingOutbox;
  late ExpenseRepository expenses;
  late ShoppingRepository shopping;
  late ReferenceRepository reference;
  late NoopEditScheduler scheduler;
  late FakeAiApi ai;
  late _Picker picker;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    outbox = ExpenseOutbox(db);
    shoppingOutbox = ShoppingOutbox(db);
    expenses = ExpenseRepository(db, outbox, shoppingOutbox);
    shopping = ShoppingRepository(db, shoppingOutbox);
    reference = ReferenceRepository(db);
    scheduler = NoopEditScheduler();
    ai = FakeAiApi();
    picker = _Picker();
    await reference.replaceAll(ReferenceData(
      serverTime: DateTime.utc(2026, 12, 7),
      households: const [ReferenceHouseholdDto(id: 'h1', name: 'The Stefanovs', personIds: [])],
      persons: const [],
      products: const [],
    ));
  });
  tearDown(() => db.close().timeout(const Duration(seconds: 2), onTimeout: () {}));

  List<Override> overrides() => [
        expenseRepositoryProvider.overrideWithValue(expenses),
        expenseOutboxProvider.overrideWithValue(outbox),
        shoppingRepositoryProvider.overrideWithValue(shopping),
        shoppingOutboxProvider.overrideWithValue(shoppingOutbox),
        referenceRepositoryProvider.overrideWithValue(reference),
        editSyncSchedulerProvider.overrideWithValue(scheduler),
        aiApiProvider.overrideWithValue(ai),
        imagePickerProvider.overrideWithValue(picker),
        syncControllerProvider.overrideWith(FakeSyncController.new),
        outboxCountsProvider.overrideWith((ref) => Stream.value(const OutboxCounts(pending: 0, parked: 0))),
      ];

  final routes = [
    GoRoute(path: '/settings', builder: (_, _) => const Scaffold(body: Text('settings page'))),
    GoRoute(path: '/expenses', builder: (_, _) => ExpensesScreen(clock: () => DateTime(2026, 12, 8))),
    GoRoute(path: '/shopping', builder: (_, _) => const Scaffold(body: Text('shopping page'))),
    GoRoute(path: '/shopping/:id', builder: (_, s) => ShoppingListScreen(listId: s.pathParameters['id']!)),
  ];

  Future<void> open(WidgetTester tester, String location, {String locale = 'en'}) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpRouted(tester, routes, location, overrides(), locale: locale);
  }

  group('expenses screen', () {
    testWidgets('shows the month with totals per currency and category, and only that month\'s expenses', (tester) async {
      await expenses.applyPull(upserts: [
        serverExpense('a', cents: 1000, date: '2026-12-01', description: 'Market'),
        serverExpense('b', cents: 2500, date: '2026-12-05', category: 2, description: 'Bus pass'),
        serverExpense('c', cents: 9000, date: '2026-12-06', description: 'Shop in Sofia', currency: 'BGN'),
        serverExpense('old', cents: 7700, date: '2026-11-30', description: 'November thing'),
      ], removeIds: {});
      await open(tester, '/expenses');

      expect(tester.widget<Text>(find.byKey(const Key('month-label'))).data, 'December 2026');
      expect(find.text('Total: 35.00 EUR'), findsOneWidget);
      expect(find.text('Total: 90.00 BGN'), findsOneWidget);
      expect(find.text('Transport: 25.00'), findsOneWidget);
      expect(find.text('Market'), findsOneWidget);
      expect(find.text('November thing'), findsNothing);
      await unmountAll(tester);
    });

    testWidgets('the arrows move between months; an empty month says so', (tester) async {
      await expenses.applyPull(upserts: [serverExpense('old', cents: 7700, date: '2026-11-30', description: 'November thing')], removeIds: {});
      await open(tester, '/expenses');
      expect(find.text('No expenses this month.'), findsOneWidget);

      await tester.tap(find.byKey(const Key('month-previous')));
      await tester.pumpAndSettle();

      expect(tester.widget<Text>(find.byKey(const Key('month-label'))).data, 'November 2026');
      expect(find.text('November thing'), findsOneWidget);
      expect(find.text('Total: 77.00 EUR'), findsOneWidget);

      await tester.tap(find.byKey(const Key('month-next')));
      await tester.tap(find.byKey(const Key('month-next')));
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(find.byKey(const Key('month-label'))).data, 'January 2027', reason: 'rolls over the year');
      await unmountAll(tester);
    });

    testWidgets('adding an expense validates the amount, saves it offline and shows it as waiting', (tester) async {
      await open(tester, '/expenses');

      await tester.tap(find.byKey(const Key('add-expense-fab')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('expense-save')));
      await tester.pumpAndSettle();
      expect(find.text('Enter a number greater than zero.'), findsOneWidget, reason: 'an empty amount is refused');

      await tester.enterText(find.byKey(const Key('expense-amount')), '12,5');
      await tester.enterText(find.byKey(const Key('expense-description')), 'Pharmacy');
      await tester.tap(find.byKey(const Key('expense-category')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Health').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('expense-save')));
      await tester.pumpAndSettle();

      final queued = (await outbox.all()).single;
      expect(queued.type, ExpenseCommandType.logExpense);
      expect(queued.payload['amountCents'], 1250);
      expect(queued.payload['category'], 6);
      expect(queued.payload['householdId'], 'h1');
      expect(queued.payload['expenseDate'], '2026-12-08');
      expect(find.text('Pharmacy'), findsOneWidget);
      expect(find.text('Total: 12.50 EUR'), findsOneWidget);
      expect(find.textContaining('Waiting to sync'), findsOneWidget);
      expect(scheduler.edits, 1);
      await unmountAll(tester);
    });

    testWidgets('with no household known yet it asks to sync instead of opening the dialog', (tester) async {
      await reference.replaceAll(ReferenceData(serverTime: DateTime.utc(2026), households: const [], persons: const [], products: const []));
      await open(tester, '/expenses');

      await tester.tap(find.byKey(const Key('add-expense-fab')));
      await tester.pumpAndSettle();

      expect(find.textContaining('Sync once'), findsOneWidget);
      expect(find.byKey(const Key('expense-save')), findsNothing);
      await unmountAll(tester);
    });

    testWidgets('deleting an expense removes it at once and queues the delete', (tester) async {
      await expenses.applyPull(upserts: [serverExpense('a', description: 'Market', date: '2026-12-01')], removeIds: {});
      await open(tester, '/expenses');

      await tester.tap(find.byKey(const Key('expense-delete-a')));
      await tester.pumpAndSettle();

      expect(find.text('Market'), findsNothing);
      expect((await outbox.all()).single.type, ExpenseCommandType.deleteExpense);
      await unmountAll(tester);
    });

    testWidgets('a refused expense is flagged and stays until dismissed', (tester) async {
      final id = await expenses.log(householdId: 'h1', amountCents: 500, currency: 'EUR', expenseDate: '2026-12-02', category: 1, description: 'Refused one');
      final command = (await outbox.all()).single;
      await outbox.reject(command.id, 'You are not a member of the specified household.');
      await open(tester, '/expenses');

      expect(find.byKey(const Key('expenses-rejected')), findsOneWidget);
      expect(find.byKey(Key('expense-dismiss-$id')), findsOneWidget);

      await tester.tap(find.byKey(Key('expense-dismiss-${command.id}')));
      await tester.pumpAndSettle();

      expect(find.text('Refused one'), findsNothing);
      expect(await outbox.all(), isEmpty);
      await unmountAll(tester);
    });

    testWidgets('renders in Bulgarian', (tester) async {
      await expenses.applyPull(upserts: [serverExpense('a', cents: 1000, date: '2026-12-01', description: 'Пазар')], removeIds: {});
      await open(tester, '/expenses', locale: 'bg');

      expect(find.text('Разходи'), findsOneWidget);
      expect(find.text('Общо: 10,00 EUR'), findsOneWidget);
      expect(find.text('Храна: 10,00'), findsOneWidget);
      await unmountAll(tester);
    });
  });

  group('shopping: bought, with an expense', () {
    setUp(() async {
      await shopping.applyPull(upserts: [
        ShoppingListDto(
          id: 'l1',
          name: 'Weekend',
          householdId: 'h1',
          updatedAt: DateTime.utc(2026, 12, 7),
          items: const [
            ShoppingItemDto(id: 'i1', productName: 'Milk', quantity: 2, unit: 'l', isPurchased: false),
            ShoppingItemDto(id: 'i2', productName: 'Eggs', quantity: 6, unit: '', isPurchased: true),
          ],
        ),
      ], removeIds: {});
    });

    testWidgets('the payments button is only on items still to buy; it asks the price, then ticks and records it',
        (tester) async {
      await open(tester, '/shopping/l1');
      expect(find.byKey(const Key('purchase-expense-i1')), findsOneWidget);
      expect(find.byKey(const Key('purchase-expense-i2')), findsNothing);

      await tester.tap(find.byKey(const Key('purchase-expense-i1')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('expense-category')), findsNothing, reason: 'a shopping purchase is always food');
      expect(tester.widget<TextFormField>(find.byKey(const Key('expense-description'))).controller!.text, 'Milk');
      await tester.enterText(find.byKey(const Key('expense-amount')), '3.20');
      await tester.tap(find.byKey(const Key('expense-save')));
      await tester.pumpAndSettle();

      expect((await shopping.watchDetail('l1').first)!.items.firstWhere((i) => i.id == 'i1').isPurchased, isTrue);
      expect((await expenses.watchAll().first).single.expense.amountCents, 320);
      final queued = (await shoppingOutbox.all()).single;
      expect(queued.type, ShoppingCommandType.purchaseWithExpense);
      expect(queued.payload['description'], 'Milk');
      expect(scheduler.edits, 1);
      await unmountAll(tester);
    });
  });

  group('AI on the expenses screen', () {
    testWidgets('scanning a receipt opens the form filled in; nothing is saved until Save', (tester) async {
      ai.receipt = const ExtractedReceipt(amount: 12.5, currency: 'BGN', date: '2026-12-01', merchantName: 'Lidl');
      await open(tester, '/expenses');

      await tester.tap(find.byKey(const Key('scan-receipt')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('scan-gallery')));
      await tester.pumpAndSettle();

      expect(ai.receiptCalls, 1);
      expect(tester.widget<TextFormField>(find.byKey(const Key('expense-amount'))).controller!.text, '12.50');
      expect(tester.widget<TextFormField>(find.byKey(const Key('expense-description'))).controller!.text, 'Lidl');
      expect(find.text('BGN'), findsOneWidget);
      expect(await outbox.all(), isEmpty);

      await tester.tap(find.byKey(const Key('expense-save')));
      await tester.pumpAndSettle();

      final queued = (await outbox.all()).single;
      expect(queued.payload['amountCents'], 1250);
      expect(queued.payload['currency'], 'BGN');
      expect(queued.payload['expenseDate'], '2026-12-01');
      await unmountAll(tester);
    });

    testWidgets('a receipt dated in the future or with an unknown currency is pulled back to something valid', (tester) async {
      ai.receipt = const ExtractedReceipt(amount: 3, currency: 'XYZ', date: '2027-05-05');
      await open(tester, '/expenses');

      await tester.tap(find.byKey(const Key('scan-receipt')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('scan-camera')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('expense-save')));
      await tester.pumpAndSettle();

      final queued = (await outbox.all()).single;
      expect(queued.payload['currency'], 'EUR');
      expect(queued.payload['expenseDate'], '2026-12-08', reason: 'never in the future');
      await unmountAll(tester);
    });

    testWidgets('backing out of the picker makes no AI call', (tester) async {
      picker.next = null;
      await open(tester, '/expenses');

      await tester.tap(find.byKey(const Key('scan-receipt')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('scan-camera')));
      await tester.pumpAndSettle();

      expect(ai.receiptCalls, 0);
      expect(find.byKey(const Key('expense-save')), findsNothing);
      await unmountAll(tester);
    });

    testWidgets('offline, scanning says so in one line and opens nothing', (tester) async {
      ai.error = const NetworkException();
      await open(tester, '/expenses');

      await tester.tap(find.byKey(const Key('scan-receipt')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('scan-gallery')));
      await tester.pumpAndSettle();

      expect(find.text('Cannot reach the server. Check your connection.'), findsOneWidget);
      expect(find.byKey(const Key('expense-save')), findsNothing);
      await unmountAll(tester);
    });

    testWidgets('insights are fetched only when asked, for the month on screen, and shown as a list', (tester) async {
      ai.insight = const ExpenseInsight(summary: 'Food is up.', keyFindings: ['Food +20%'], recommendations: ['Plan meals'], needsReview: true);
      await open(tester, '/expenses');
      expect(ai.insightCalls, 0, reason: 'opening the screen costs nothing');

      await tester.tap(find.byKey(const Key('expense-insights')));
      await tester.pumpAndSettle();

      expect(ai.insightCalls, 1);
      expect(find.text('Food is up.'), findsOneWidget);
      expect(find.text('• Food +20%'), findsOneWidget);
      expect(find.text('• Plan meals'), findsOneWidget);
      expect(find.textContaining('not sure'), findsOneWidget);
      await unmountAll(tester);
    });

    testWidgets('insights failing shows the plain error line', (tester) async {
      ai.error = const ServerUnavailableException();
      await open(tester, '/expenses');

      await tester.tap(find.byKey(const Key('expense-insights')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('insights-error')), findsOneWidget);
      expect(find.text('The server is starting up. Try again in a minute.'), findsOneWidget);
      await unmountAll(tester);
    });
  });
}

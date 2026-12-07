import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:recipes_flutter/core/api/api_client.dart';
import 'package:recipes_flutter/core/api/api_exceptions.dart';
import 'package:recipes_flutter/core/db/app_database.dart';
import 'package:recipes_flutter/core/sync/sync_ports.dart';
import 'package:recipes_flutter/features/expenses/api/expense_dto.dart';
import 'package:recipes_flutter/features/expenses/api/expense_sync_api.dart';
import 'package:recipes_flutter/features/expenses/data/expense_outbox.dart';
import 'package:recipes_flutter/features/expenses/data/expense_repository.dart';
import 'package:recipes_flutter/features/expenses/logic/expense_report.dart';
import 'package:recipes_flutter/features/shopping/api/shopping_dto.dart';
import 'package:recipes_flutter/features/shopping/data/shopping_outbox.dart';
import 'package:recipes_flutter/features/shopping/data/shopping_repository.dart';

class _MockClient extends Mock implements ApiClient {}

class _NoApi extends ExpenseSyncApi {
  _NoApi() : super(ApiClient(baseUrl: 'http://unused', tokenProvider: () async => null));
}

class FakeSender implements ExpenseSender {
  final List<int> sentIds = [];
  final Map<int, Object> failures = {};

  @override
  Future<void> send(ExpenseCommand command) async {
    sentIds.add(command.id);
    final failure = failures[command.id];
    if (failure != null) throw failure;
  }
}

ExpenseDto serverExpense(String id, {int cents = 1250, String date = '2026-12-01', int category = 1}) => ExpenseDto(
      id: id,
      householdId: 'h1',
      amountCents: cents,
      currency: 'EUR',
      expenseDate: date,
      category: category,
      description: 'Groceries',
      sourceType: 1,
      sourceReferenceId: null,
      createdAt: DateTime.utc(2026, 12, 1),
    );

void main() {
  group('report logic (pure)', () {
    test('totals one month per currency, never mixing currencies, biggest first, categories biggest first', () {
      final lines = [
        const ExpenseLine(amountCents: 1000, currency: 'EUR', category: 1, date: '2026-12-01'),
        const ExpenseLine(amountCents: 2500, currency: 'EUR', category: 2, date: '2026-12-15'),
        const ExpenseLine(amountCents: 500, currency: 'EUR', category: 1, date: '2026-12-31'),
        const ExpenseLine(amountCents: 9000, currency: 'BGN', category: 1, date: '2026-12-10'),
        const ExpenseLine(amountCents: 7700, currency: 'EUR', category: 1, date: '2026-11-30'),
        const ExpenseLine(amountCents: 7700, currency: 'EUR', category: 1, date: '2027-01-01'),
      ];

      final report = monthlyReport(lines, year: 2026, month: 12);

      expect(report.map((t) => (t.currency, t.totalCents)), [('BGN', 9000), ('EUR', 4000)]);
      expect(report[1].byCategory.entries.map((e) => (e.key, e.value)), [(2, 2500), (1, 1500)]);
    });

    test('an empty month is an empty report', () {
      expect(monthlyReport(const [], year: 2026, month: 12), isEmpty);
    });

    test('cents print exactly, with no float drift', () {
      expect(centsToDecimal(1250), '12.50');
      expect(centsToDecimal(5), '0.05');
      expect(centsToDecimal(100), '1.00');
      expect(centsToDecimal(10 * 3), '0.30');
    });

    test('typed amounts: comma or dot, at most two decimals, positive only', () {
      expect(parseAmountToCents('12,5'), 1250);
      expect(parseAmountToCents(' 12.50 '), 1250);
      expect(parseAmountToCents('7'), 700);
      expect(parseAmountToCents('0.05'), 5);
      expect(parseAmountToCents('0'), isNull);
      expect(parseAmountToCents('0.00'), isNull);
      expect(parseAmountToCents('12.345'), isNull);
      expect(parseAmountToCents('-3'), isNull);
      expect(parseAmountToCents('abc'), isNull);
      expect(parseAmountToCents(''), isNull);
      expect(parseAmountToCents(null), isNull);
    });

    test('the server amount converts to whole cents even when a float is slightly off', () {
      expect(ExpenseDto.fromJson({
        'id': 'a', 'householdId': 'h', 'amount': 19.99, 'currency': 'EUR', 'expenseDate': '2026-12-01',
        'category': 1, 'description': '', 'sourceType': 1, 'sourceReferenceId': null, 'createdAt': '2026-12-01T00:00:00Z',
      }).amountCents, 1999);
    });
  });

  group('repository and queue', () {
    late AppDatabase db;
    late ExpenseOutbox outbox;
    late ShoppingOutbox shoppingOutbox;
    late ExpenseRepository repo;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      outbox = ExpenseOutbox(db);
      shoppingOutbox = ShoppingOutbox(db);
      repo = ExpenseRepository(db, outbox, shoppingOutbox);
    });
    tearDown(() => db.close());

    Future<List<ExpenseItem>> items() => repo.watchAll().first;

    test('log shows the expense at once as waiting and queues it with the same id', () async {
      final id = await repo.log(
        householdId: 'h1',
        amountCents: 1250,
        currency: 'eur',
        expenseDate: '2026-12-07',
        category: 1,
        description: '  Milk ',
      );

      final item = (await items()).single;
      expect(item.expense.id, id);
      expect(item.expense.amountCents, 1250);
      expect(item.expense.currency, 'EUR');
      expect(item.expense.description, 'Milk');
      expect(item.state, ExpenseState.waiting);
      final queued = (await outbox.all()).single;
      expect(queued.type, ExpenseCommandType.logExpense);
      expect(queued.expenseId, id);
      expect(queued.payload['amountCents'], 1250);
    });

    test('newest first by the day it was spent', () async {
      await repo.applyPull(upserts: [serverExpense('a', date: '2026-11-01'), serverExpense('b', date: '2026-12-01')], removeIds: {});

      expect((await items()).map((i) => i.expense.id), ['b', 'a']);
    });

    test('deleting a synced expense queues a delete; one logged offline is simply forgotten', () async {
      await repo.applyPull(upserts: [serverExpense('known')], removeIds: {});
      final offline = await repo.log(householdId: 'h1', amountCents: 100, currency: 'EUR', expenseDate: '2026-12-07', category: 1);

      await repo.delete('known');
      await repo.delete(offline);

      expect(await items(), isEmpty);
      final queued = await outbox.all();
      expect(queued.single.type, ExpenseCommandType.deleteExpense);
      expect(queued.single.expenseId, 'known');
    });

    test('a refused log is flagged; dismissing removes the expense and its queue', () async {
      final id = await repo.log(householdId: 'h1', amountCents: 100, currency: 'EUR', expenseDate: '2026-12-07', category: 1);
      await outbox.reject((await outbox.all()).single.id, 'You are not a member of the specified household.');

      final refused = (await items()).single;
      expect(refused.state, ExpenseState.refused);
      await repo.dismiss(refused.command!);

      expect(await items(), isEmpty);
      expect(await outbox.all(), isEmpty);
      expect(id, isNotEmpty);
    });

    test('purchaseWithExpense ticks the item, records a food expense from the shopping list and queues ONE shopping request',
        () async {
      final shopping = ShoppingRepository(db, shoppingOutbox);
      await shopping.applyPull(upserts: [
        ShoppingListDto(
          id: 'l1',
          name: 'Weekend',
          householdId: 'h1',
          updatedAt: DateTime.utc(2026, 12, 7),
          items: const [ShoppingItemDto(id: 'i1', productName: 'Milk', quantity: 2, unit: 'l', isPurchased: false)],
        ),
      ], removeIds: {});

      final id = await repo.purchaseWithExpense(
        listId: 'l1',
        itemId: 'i1',
        householdId: 'h1',
        amountCents: 320,
        currency: 'EUR',
        expenseDate: '2026-12-07',
      );

      expect((await shopping.watchDetail('l1').first)!.items.single.isPurchased, isTrue);
      final e = (await items()).single.expense;
      expect(e.id, id);
      expect(e.category, 1);
      expect(e.sourceType, 2);
      expect(e.sourceReferenceId, 'i1');
      expect(e.description, 'Purchased from shopping list: Milk');
      expect(await outbox.all(), isEmpty, reason: 'the expense travels with the purchase, not as a second request');
      final queued = (await shoppingOutbox.all()).single;
      expect(queued.type, ShoppingCommandType.purchaseWithExpense);
      expect(queued.itemId, 'i1');
      expect(queued.payload['expenseId'], id);
      expect(queued.payload['amountCents'], 320);
    });

    test('purchaseWithExpense for an item that is not there does nothing', () async {
      final id = await repo.purchaseWithExpense(
        listId: 'l1', itemId: 'ghost', householdId: 'h1', amountCents: 100, currency: 'EUR', expenseDate: '2026-12-07');

      expect(id, isNull);
      expect(await items(), isEmpty);
      expect(await shoppingOutbox.all(), isEmpty);
    });

    test('streams stay independent of the shopping and recipe streams (own SQL text)', () async {
      final seen = <int>[];
      final shoppingSub = ShoppingRepository(db, shoppingOutbox).watchLists().listen((_) {});
      final sub = repo.watchAll().listen((l) => seen.add(l.length));
      await Future<void>.delayed(const Duration(milliseconds: 60));

      await repo.log(householdId: 'h1', amountCents: 100, currency: 'EUR', expenseDate: '2026-12-07', category: 1);
      await Future<void>.delayed(const Duration(milliseconds: 60));

      expect(seen.last, 1);
      await sub.cancel();
      await shoppingSub.cancel();
    });
  });

  group('pusher', () {
    late AppDatabase db;
    late ExpenseOutbox outbox;
    late FakeSender sender;
    late ExpensePusher pusher;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      outbox = ExpenseOutbox(db);
      sender = FakeSender();
      pusher = ExpensePusher(outbox, sender);
    });
    tearDown(() => db.close());

    Future<int> queue(String id, ExpenseCommandType type) async {
      await outbox.enqueue(type: type, expenseId: id, payload: const {});
      return (await outbox.all()).last.id;
    }

    test('accepted commands are removed in order; a 404 on a delete means it is already gone', () async {
      final log = await queue('e1', ExpenseCommandType.logExpense);
      final delete = await queue('e2', ExpenseCommandType.deleteExpense);
      sender.failures[delete] = const ApiProblemException(statusCode: 404);

      final result = await pusher.push();

      expect(sender.sentIds, [log, delete]);
      expect(result.sent, 1);
      expect(result.rejected, 0);
      expect(await outbox.all(), isEmpty);
    });

    test('a refused log is parked with the reason and blocks only its own expense', () async {
      final bad = await queue('e1', ExpenseCommandType.logExpense);
      final other = await queue('e2', ExpenseCommandType.logExpense);
      sender.failures[bad] = const ApiProblemException(statusCode: 403, detail: 'Not a member');

      final result = await pusher.push();

      expect(result.rejected, 1);
      expect(sender.sentIds, [bad, other]);
      final remaining = await outbox.all();
      expect(remaining.single.status, ExpenseCommandStatus.rejected);
      expect(remaining.single.errorMessage, 'Not a member');
    });

    test('offline and server errors leave the command queued and are rethrown', () async {
      final id = await queue('e1', ExpenseCommandType.logExpense);
      sender.failures[id] = const NetworkException();
      await expectLater(pusher.push(), throwsA(isA<NetworkException>()));
      sender.failures[id] = const ApiProblemException(statusCode: 503);
      await expectLater(pusher.push(), throwsA(isA<ApiProblemException>()));

      expect((await outbox.pending()).single.id, id);
    });
  });

  group('HTTP bodies', () {
    late AppDatabase db;

    setUp(() => db = AppDatabase(NativeDatabase.memory()));
    tearDown(() => db.close());

    test('logging posts the client id, the amount in units, the household and an idempotency key', () async {
      final client = _MockClient();
      when(() => client.postJson(any(), any(), headers: any(named: 'headers'))).thenAnswer((_) async => null);
      final repo = ExpenseRepository(db, ExpenseOutbox(db), ShoppingOutbox(db));
      final id = await repo.log(householdId: 'h1', amountCents: 1250, currency: 'EUR', expenseDate: '2026-12-07', category: 3, description: 'Rent share');
      final command = (await ExpenseOutbox(db).all()).single;

      await HttpExpenseSender(client).send(command);

      final captured = verify(() => client.postJson('/api/expenses', captureAny(), headers: captureAny(named: 'headers'))).captured;
      expect(captured[0], {
        'id': id,
        'amount': 12.5,
        'currency': 'EUR',
        'expenseDate': '2026-12-07',
        'category': 3,
        'description': 'Rent share',
        'sourceType': 1,
        'sourceReferenceId': null,
        'householdId': 'h1',
      });
      expect(captured[1], {'Idempotency-Key': command.idempotencyKey});
    });

    test('a shopping purchase posts the expense id and amount to the purchase-with-expense endpoint', () async {
      final client = _MockClient();
      when(() => client.postJson(any(), any(), headers: any(named: 'headers'))).thenAnswer((_) async => null);
      final shoppingOutbox = ShoppingOutbox(db);
      await shoppingOutbox.enqueue(
        type: ShoppingCommandType.purchaseWithExpense,
        listId: 'l1',
        itemId: 'i1',
        payload: {'expenseId': 'x1', 'amountCents': 320, 'currency': 'EUR', 'expenseDate': '2026-12-07', 'description': null},
      );
      final command = (await shoppingOutbox.all()).single;

      await HttpShoppingSender(client).send(command);

      final captured = verify(() => client.postJson('/api/shopping-lists/l1/items/i1/purchase-with-expense', captureAny(), headers: captureAny(named: 'headers'))).captured;
      expect(captured[0], {'amount': 3.2, 'currency': 'EUR', 'expenseDate': '2026-12-07', 'description': null, 'expenseId': 'x1'});
      expect(captured[1], {'Idempotency-Key': command.idempotencyKey});
    });
  });

  group('sync resource', () {
    late AppDatabase db;
    late ExpenseOutbox outbox;
    late ExpenseRepository repo;
    late ExpenseSyncResource resource;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      outbox = ExpenseOutbox(db);
      repo = ExpenseRepository(db, outbox, ShoppingOutbox(db));
      resource = ExpenseSyncResource(_NoApi(), repo, outbox);
    });
    tearDown(() => db.close());

    PullBatch batch(List<ExpenseDto> items) => PullBatch(
          serverTime: DateTime.utc(2026, 12, 7),
          itemIds: [for (final i in items) i.id],
          liveIds: [for (final i in items) i.id],
          payload: items,
        );

    test('an expense logged offline is not offered as "deleted on the server"', () async {
      await repo.applyPull(upserts: [serverExpense('server')], removeIds: {});
      final offline = await repo.log(householdId: 'h1', amountCents: 100, currency: 'EUR', expenseDate: '2026-12-07', category: 1);

      final local = await resource.localIds();

      expect(local, {'server'});
      expect(local, isNot(contains(offline)));
    });

    test('an expense with a queued delete is not brought back by a pull', () async {
      await repo.applyPull(upserts: [serverExpense('known')], removeIds: {});
      await repo.delete('known');

      await resource.commit(batches: [batch([serverExpense('known')])], removeIds: {});

      expect(await repo.allIds(), isEmpty);
    });

    test('other expenses are applied and removed as the server says', () async {
      await repo.applyPull(upserts: [serverExpense('a'), serverExpense('gone')], removeIds: {});

      await resource.commit(batches: [batch([serverExpense('a', cents: 999), serverExpense('new')])], removeIds: {'gone'});

      expect(await repo.allIds(), {'a', 'new'});
      expect((await repo.watchAll().first).firstWhere((i) => i.expense.id == 'a').expense.amountCents, 999);
    });
  });
}

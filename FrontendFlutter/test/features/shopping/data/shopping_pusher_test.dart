import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipes_flutter/core/api/api_exceptions.dart';
import 'package:recipes_flutter/core/db/app_database.dart';
import 'package:recipes_flutter/features/shopping/data/shopping_outbox.dart';

class FakeShoppingSender implements ShoppingSender {
  final List<int> sentIds = [];
  final Map<int, Object> failures = {};

  @override
  Future<void> send(ShoppingCommand command) async {
    sentIds.add(command.id);
    final failure = failures[command.id];
    if (failure != null) throw failure;
  }
}

ApiProblemException problem(int status, {String? detail}) => ApiProblemException(statusCode: status, detail: detail);

void main() {
  late AppDatabase db;
  late ShoppingOutbox outbox;
  late FakeShoppingSender sender;
  late ShoppingPusher pusher;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    outbox = ShoppingOutbox(db);
    sender = FakeShoppingSender();
    pusher = ShoppingPusher(outbox, sender);
  });
  tearDown(() => db.close());

  Future<int> add(String list, ShoppingCommandType type, {String? item}) async {
    await outbox.enqueue(type: type, listId: list, itemId: item, payload: {'name': 'x'});
    return (await outbox.all()).last.id;
  }

  test('accepted commands are removed in order and the drained lists reported', () async {
    final a = await add('l1', ShoppingCommandType.createList);
    final b = await add('l1', ShoppingCommandType.addItem, item: 'i1');

    final result = await pusher.push();

    expect(sender.sentIds, [a, b]);
    expect(result.sent, 2);
    expect(result.drainedListIds, {'l1'});
    expect(await outbox.all(), isEmpty);
  });

  test('a 404 on a removal or a purchase means it is already done', () async {
    final purchase = await add('l1', ShoppingCommandType.setPurchased, item: 'i1');
    final remove = await add('l1', ShoppingCommandType.removeItem, item: 'i2');
    final delete = await add('l2', ShoppingCommandType.deleteList);
    sender.failures
      ..[purchase] = problem(404)
      ..[remove] = problem(404)
      ..[delete] = problem(404);

    final result = await pusher.push();

    expect(result.rejected, 0);
    expect(await outbox.all(), isEmpty);
    expect(result.drainedListIds, {'l1', 'l2'});
  });

  test('a refused add is parked with the reason and blocks only its own list', () async {
    final bad = await add('l1', ShoppingCommandType.addItem, item: 'i1');
    final later = await add('l1', ShoppingCommandType.setPurchased, item: 'i0');
    final other = await add('l2', ShoppingCommandType.addItem, item: 'i9');
    sender.failures[bad] = problem(404, detail: 'Shopping list not found.');

    final result = await pusher.push();

    expect(result.rejected, 1);
    expect(sender.sentIds, [bad, other], reason: 'the later command for l1 waits; l2 is unaffected');
    final remaining = await outbox.all();
    expect(remaining.map((c) => c.id), [bad, later]);
    final parked = remaining.first;
    expect(parked.status, ShoppingCommandStatus.rejected);
    expect(parked.errorMessage, 'Shopping list not found.');
    expect(result.drainedListIds, {'l2'});
  });

  test('a list with a parked command stays blocked on the next run', () async {
    final bad = await add('l1', ShoppingCommandType.createList);
    sender.failures[bad] = problem(403, detail: 'Not a member');
    await pusher.push();
    final later = await add('l1', ShoppingCommandType.addItem, item: 'i1');
    sender.sentIds.clear();

    await pusher.push();

    expect(sender.sentIds, isNot(contains(later)));
  });

  test('server errors and being offline leave everything queued and are rethrown', () async {
    final a = await add('l1', ShoppingCommandType.addItem, item: 'i1');
    sender.failures[a] = problem(503);
    await expectLater(pusher.push(), throwsA(isA<ApiProblemException>()));

    sender.failures[a] = const NetworkException();
    await expectLater(pusher.push(), throwsA(isA<NetworkException>()));

    expect((await outbox.pending()).single.id, a);
  });

  test('queue helpers: created offline, lists with commands, oldest pending', () async {
    expect(await outbox.oldestPendingCreatedAt(), isNull);
    await add('l1', ShoppingCommandType.createList);
    await add('l2', ShoppingCommandType.removeItem, item: 'i');

    expect(await outbox.listIdsCreatedOffline(), {'l1'});
    expect(await outbox.listIdsWithCommands(), {'l1', 'l2'});
    expect(await outbox.oldestPendingCreatedAt(), isNotNull);
  });
}

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipes_flutter/core/db/app_database.dart';
import 'package:recipes_flutter/features/shopping/api/shopping_dto.dart';
import 'package:recipes_flutter/features/shopping/data/shopping_outbox.dart';
import 'package:recipes_flutter/features/shopping/data/shopping_repository.dart';

ShoppingListDto serverList({
  String id = 'l1',
  String name = 'Weekend',
  List<ShoppingItemDto> items = const [],
}) =>
    ShoppingListDto(id: id, name: name, householdId: 'h1', updatedAt: DateTime.utc(2026, 12, 7), items: items);

const milk = ShoppingItemDto(id: 'i1', productName: 'Milk', quantity: 2, unit: 'l', isPurchased: false);

void main() {
  late AppDatabase db;
  late ShoppingOutbox outbox;
  late ShoppingRepository repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    outbox = ShoppingOutbox(db);
    repo = ShoppingRepository(db, outbox);
  });
  tearDown(() => db.close());

  Future<ShoppingListDetail?> detail(String id) => repo.watchDetail(id).first;

  test('createList is visible immediately and queued with the same id', () async {
    final id = await repo.createList(name: '  Party  ', householdId: 'h1');

    expect((await detail(id))!.list.name, 'Party');
    final queued = (await outbox.all()).single;
    expect(queued.type, ShoppingCommandType.createList);
    expect(queued.listId, id);
    expect(queued.payload, {'name': 'Party', 'householdId': 'h1'});
  });

  test('addItem shows the line and queues it; the same product and unit merges like the server does', () async {
    await repo.applyPull(upserts: [serverList()], removeIds: {});

    await repo.addItem('l1', name: 'Milk', quantity: 2, unit: 'l');
    await repo.addItem('l1', name: 'milk', quantity: 1, unit: 'L');
    await repo.addItem('l1', name: 'Milk', quantity: 1, unit: 'ml');

    final items = (await detail('l1'))!.items;
    expect(items, hasLength(2));
    expect(items.firstWhere((i) => i.unit == 'l').quantity, 3);
    expect(items.firstWhere((i) => i.unit == 'ml').quantity, 1);
    final queued = await outbox.all();
    expect(queued.map((c) => c.type), everyElement(ShoppingCommandType.addItem));
    expect(queued, hasLength(3));
    expect({for (final c in queued) c.itemId}, hasLength(3), reason: 'every request has its own client id');
  });

  test('setPurchased flips the item and queues the new state', () async {
    await repo.applyPull(upserts: [serverList(items: [milk])], removeIds: {});

    await repo.setPurchased('l1', 'i1', true);

    expect((await detail('l1'))!.items.single.isPurchased, isTrue);
    final queued = (await outbox.all()).single;
    expect(queued.type, ShoppingCommandType.setPurchased);
    expect(queued.itemId, 'i1');
    expect(queued.payload, {'purchased': true});
  });

  test('ticking and unticking again and again keeps one queued change per item: the last one', () async {
    const eggs = ShoppingItemDto(id: 'i2', productName: 'Eggs', quantity: 6, unit: '', isPurchased: false);
    await repo.applyPull(upserts: [serverList(items: [milk, eggs])], removeIds: {});

    await repo.setPurchased('l1', 'i1', true);
    await repo.setPurchased('l1', 'i2', true);
    await repo.setPurchased('l1', 'i1', false);
    await repo.setPurchased('l1', 'i1', true);

    final queued = await outbox.all();
    expect(queued, hasLength(2));
    expect({for (final c in queued) c.itemId!: c.payload['purchased']}, {'i1': true, 'i2': true});
    expect((await detail('l1'))!.items.every((i) => i.isPurchased), isTrue);
  });

  test('a refused change stays parked when the same item is ticked again', () async {
    await repo.applyPull(upserts: [serverList(items: [milk])], removeIds: {});
    await repo.setPurchased('l1', 'i1', true);
    await outbox.reject((await outbox.all()).single.id, 'nope');

    await repo.setPurchased('l1', 'i1', false);

    final queued = await outbox.all();
    expect(queued.map((c) => c.status), [ShoppingCommandStatus.rejected, ShoppingCommandStatus.pending]);
  });

  test('items still to buy sort before bought ones, alphabetically', () async {
    await repo.applyPull(upserts: [
      serverList(items: [
        const ShoppingItemDto(id: 'a', productName: 'Apples', quantity: 1, unit: '', isPurchased: true),
        const ShoppingItemDto(id: 'c', productName: 'carrots', quantity: 1, unit: '', isPurchased: false),
        const ShoppingItemDto(id: 'b', productName: 'Bread', quantity: 1, unit: '', isPurchased: false),
      ]),
    ], removeIds: {});

    expect((await detail('l1'))!.items.map((i) => i.productName), ['Bread', 'carrots', 'Apples']);
  });

  test('removeItem deletes the line and queues the removal', () async {
    await repo.applyPull(upserts: [serverList(items: [milk])], removeIds: {});

    await repo.removeItem('l1', 'i1');

    expect((await detail('l1'))!.items, isEmpty);
    expect((await outbox.all()).single.type, ShoppingCommandType.removeItem);
  });

  test('deleting a list the server knows queues a delete', () async {
    await repo.applyPull(upserts: [serverList(items: [milk])], removeIds: {});

    await repo.deleteList('l1');

    expect(await detail('l1'), isNull);
    expect((await outbox.all()).single.type, ShoppingCommandType.deleteList);
  });

  test('deleting a list created offline forgets everything instead of sending create + delete', () async {
    final id = await repo.createList(name: 'Party', householdId: 'h1');
    await repo.addItem(id, name: 'Chips', quantity: 1, unit: '');

    await repo.deleteList(id);

    expect(await detail(id), isNull);
    expect(await outbox.all(), isEmpty);
  });

  test('dismissing a refused create removes the local list and its queue; other commands just go', () async {
    final id = await repo.createList(name: 'Party', householdId: 'h1');
    await repo.addItem(id, name: 'Chips', quantity: 1, unit: '');
    final create = (await outbox.all()).first;

    await repo.dismiss(create);

    expect(await detail(id), isNull);
    expect(await outbox.all(), isEmpty);

    await repo.applyPull(upserts: [serverList(items: [milk])], removeIds: {});
    await repo.removeItem('l1', 'i1');
    await repo.dismiss((await outbox.all()).single);
    expect(await outbox.all(), isEmpty);
    expect(await detail('l1'), isNotNull);
  });

  test('applyPull replaces the items of a list and removes lists gone from the server', () async {
    await repo.applyPull(upserts: [serverList(items: [milk]), serverList(id: 'l2', name: 'Other')], removeIds: {});
    expect(await repo.allIds(), {'l1', 'l2'});

    await repo.applyPull(upserts: [serverList(name: 'Weekend 2')], removeIds: {'l2'});

    expect(await repo.allIds(), {'l1'});
    final d = (await detail('l1'))!;
    expect(d.list.name, 'Weekend 2');
    expect(d.items, isEmpty);
  });

  test('the summary counts items still to buy; the household default is the most common one', () async {
    await repo.applyPull(upserts: [
      serverList(items: [
        milk,
        const ShoppingItemDto(id: 'i2', productName: 'Eggs', quantity: 6, unit: '', isPurchased: true),
      ]),
    ], removeIds: {});

    final summary = (await repo.watchLists().first).single;
    expect(summary.openCount, 1);
    expect(summary.totalCount, 2);
    expect(await repo.defaultHouseholdId(), 'h1');
  });

  test('a child-only change refreshes the list stream', () async {
    await repo.applyPull(upserts: [serverList(items: [milk])], removeIds: {});
    final seen = <int>[];
    final sub = repo.watchLists().listen((l) => seen.add(l.single.openCount));
    await Future<void>.delayed(const Duration(milliseconds: 50));

    await repo.setPurchased('l1', 'i1', true);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await sub.cancel();

    expect(seen.first, 1);
    expect(seen.last, 0);
  });
}

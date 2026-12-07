import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipes_flutter/core/api/api_client.dart';
import 'package:recipes_flutter/core/db/app_database.dart';
import 'package:recipes_flutter/core/sync/sync_ports.dart';
import 'package:recipes_flutter/features/shopping/api/shopping_dto.dart';
import 'package:recipes_flutter/features/shopping/api/shopping_sync_api.dart';
import 'package:recipes_flutter/features/shopping/data/shopping_outbox.dart';
import 'package:recipes_flutter/features/shopping/data/shopping_repository.dart';
import 'package:recipes_flutter/features/shopping/data/shopping_sync_resource.dart';

class _NoApi extends ShoppingSyncApi {
  _NoApi() : super(ApiClient(baseUrl: 'http://unused', tokenProvider: () async => null));
}

ShoppingListDto list(String id, String name) =>
    ShoppingListDto(id: id, name: name, householdId: 'h1', updatedAt: DateTime.utc(2026, 12, 7), items: const []);

void main() {
  late AppDatabase db;
  late ShoppingOutbox outbox;
  late ShoppingRepository repo;
  late ShoppingSyncResource resource;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    outbox = ShoppingOutbox(db);
    repo = ShoppingRepository(db, outbox);
    resource = ShoppingSyncResource(_NoApi(), repo, outbox);
  });
  tearDown(() => db.close());

  PullBatch batch(List<ShoppingListDto> items) => PullBatch(
        serverTime: DateTime.utc(2026, 12, 7),
        itemIds: [for (final i in items) i.id],
        liveIds: [for (final i in items) i.id],
        payload: items,
      );

  test('a list created offline is not offered as "deleted on the server"', () async {
    await repo.applyPull(upserts: [list('server', 'Known')], removeIds: {});
    final offline = await repo.createList(name: 'Mine', householdId: 'h1');

    final local = await resource.localIds();

    expect(local, {'server'});
    expect(local, isNot(contains(offline)));
  });

  test('a pull does not overwrite or remove a list that has queued edits', () async {
    await repo.applyPull(upserts: [list('l1', 'Old name')], removeIds: {});
    await repo.addItem('l1', name: 'Milk', quantity: 1, unit: 'l');

    await resource.commit(batches: [batch([list('l1', 'Server name')])], removeIds: {'l1'});

    final d = (await repo.watchDetail('l1').first)!;
    expect(d.list.name, 'Old name');
    expect(d.items.single.productName, 'Milk');
  });

  test('lists without queued edits are replaced and removed as the server says', () async {
    await repo.applyPull(upserts: [list('l1', 'Old'), list('gone', 'Gone')], removeIds: {});

    await resource.commit(batches: [batch([list('l1', 'New')])], removeIds: {'gone'});

    expect(await repo.allIds(), {'l1'});
    expect((await repo.watchDetail('l1').first)!.list.name, 'New');
  });
}

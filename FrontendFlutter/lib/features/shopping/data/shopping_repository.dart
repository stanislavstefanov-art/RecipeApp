import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/db/app_database.dart';
import '../api/shopping_dto.dart';
import 'shopping_outbox.dart';

class ShoppingListSummary {
  const ShoppingListSummary({required this.list, required this.openCount, required this.totalCount});

  final ShoppingListRow list;
  final int openCount;
  final int totalCount;
}

class ShoppingListDetail {
  const ShoppingListDetail({required this.list, required this.items});

  final ShoppingListRow list;

  /// Still to buy first, then bought; each group alphabetical.
  final List<ShoppingItemRow> items;
}

/// Local shopping lists. Every edit changes the database and queues the command in one transaction, so what the
/// user sees and what will be sent can never disagree.
class ShoppingRepository {
  ShoppingRepository(this._db, this._outbox, {Uuid? uuid, DateTime Function()? clock})
      : _uuid = uuid ?? const Uuid(),
        _clock = clock ?? (() => DateTime.now().toUtc());

  final AppDatabase _db;
  final ShoppingOutbox _outbox;
  final Uuid _uuid;
  final DateTime Function() _clock;

  // Both lists and items feed these screens, so both are watched (a child-only change must refresh the UI).
  // drift shares a watch stream between queries with identical SQL (and keeps the first one's tables), so each
  // 'something changed' stream needs SQL of its own.
  Stream<void> _changes() => _db.customSelect("SELECT 'shopping'", readsFrom: {_db.shoppingLists, _db.shoppingItems}).watch();

  Stream<List<ShoppingListSummary>> watchLists() => _changes().asyncMap((_) async {
        final lists = await (_db.select(_db.shoppingLists)..orderBy([(l) => OrderingTerm(expression: l.name)])).get();
        final items = await _db.select(_db.shoppingItems).get();
        return [
          for (final l in lists)
            ShoppingListSummary(
              list: l,
              openCount: items.where((i) => i.listId == l.id && !i.isPurchased).length,
              totalCount: items.where((i) => i.listId == l.id).length,
            ),
        ];
      });

  Stream<ShoppingListDetail?> watchDetail(String listId) => _changes().asyncMap((_) async {
        final list = await (_db.select(_db.shoppingLists)..where((l) => l.id.equals(listId))).getSingleOrNull();
        if (list == null) return null;
        final items = await (_db.select(_db.shoppingItems)..where((i) => i.listId.equals(listId))).get();
        items.sort((a, b) {
          if (a.isPurchased != b.isPurchased) return a.isPurchased ? 1 : -1;
          return a.productName.toLowerCase().compareTo(b.productName.toLowerCase());
        });
        return ShoppingListDetail(list: list, items: items);
      });

  Future<Set<String>> allIds() async => {for (final l in await _db.select(_db.shoppingLists).get()) l.id};

  /// The household new lists go to: the most common one among the lists already on the phone.
  Future<String?> defaultHouseholdId() async {
    final counts = <String, int>{};
    for (final l in await _db.select(_db.shoppingLists).get()) {
      final h = l.householdId;
      if (h != null) counts[h] = (counts[h] ?? 0) + 1;
    }
    if (counts.isEmpty) return null;
    return counts.entries.reduce((a, b) => b.value > a.value ? b : a).key;
  }

  // ---- edits (offline)

  Future<String> createList({required String name, required String householdId}) => _db.transaction(() async {
        final id = _uuid.v4();
        await _db.into(_db.shoppingLists).insert(ShoppingListsCompanion.insert(
              id: id,
              name: name.trim(),
              householdId: Value(householdId),
              updatedAt: _clock(),
            ));
        await _outbox.enqueue(
          type: ShoppingCommandType.createList,
          listId: id,
          payload: {'name': name.trim(), 'householdId': householdId},
        );
        return id;
      });

  /// Same product and unit as a line already on the list adds to it, like the server does.
  Future<void> addItem(String listId, {required String name, required double quantity, required String unit}) =>
      _db.transaction(() async {
        final cleanName = name.trim();
        final cleanUnit = unit.trim();
        final existing = await (_db.select(_db.shoppingItems)..where((i) => i.listId.equals(listId))).get();
        final same = existing
            .where((i) =>
                i.productName.toLowerCase() == cleanName.toLowerCase() && i.unit.toLowerCase() == cleanUnit.toLowerCase())
            .firstOrNull;

        if (same != null) {
          await (_db.update(_db.shoppingItems)..where((i) => i.id.equals(same.id)))
              .write(ShoppingItemsCompanion(quantity: Value(same.quantity + quantity)));
        } else {
          await _db.into(_db.shoppingItems).insert(ShoppingItemsCompanion.insert(
                id: _uuid.v4(),
                listId: listId,
                productName: cleanName,
                quantity: quantity,
                unit: cleanUnit,
              ));
        }
        // The server merges the same way, whichever id the request carries.
        await _outbox.enqueue(
          type: ShoppingCommandType.addItem,
          listId: listId,
          itemId: _uuid.v4(),
          payload: {'name': cleanName, 'quantity': quantity, 'unit': cleanUnit},
        );
      });

  Future<void> setPurchased(String listId, String itemId, bool purchased) => _db.transaction(() async {
        await (_db.update(_db.shoppingItems)..where((i) => i.id.equals(itemId)))
            .write(ShoppingItemsCompanion(isPurchased: Value(purchased)));
        // Ticking and unticking over and over must not pile up changes: the newest replaces the unsent one.
        await _outbox.deletePendingFor(itemId, ShoppingCommandType.setPurchased);
        await _outbox.enqueue(
          type: ShoppingCommandType.setPurchased,
          listId: listId,
          itemId: itemId,
          payload: {'purchased': purchased},
        );
      });

  Future<void> removeItem(String listId, String itemId) => _db.transaction(() async {
        await (_db.delete(_db.shoppingItems)..where((i) => i.id.equals(itemId))).go();
        await _outbox.enqueue(type: ShoppingCommandType.removeItem, listId: listId, itemId: itemId, payload: const {});
      });

  Future<void> deleteList(String listId) => _db.transaction(() async {
        final createdOffline = await _outbox.listIdsCreatedOffline();
        await (_db.delete(_db.shoppingItems)..where((i) => i.listId.equals(listId))).go();
        await (_db.delete(_db.shoppingLists)..where((l) => l.id.equals(listId))).go();
        if (createdOffline.contains(listId)) {
          // The server never heard of it: forget everything about it instead of sending a create then a delete.
          await _outbox.deleteAllForList(listId);
        } else {
          await _outbox.enqueue(type: ShoppingCommandType.deleteList, listId: listId, payload: const {});
        }
      });

  /// Dismissing a refused command. A refused create takes the whole local list with it.
  Future<void> dismiss(ShoppingCommand command) => _db.transaction(() async {
        if (command.type == ShoppingCommandType.createList) {
          await (_db.delete(_db.shoppingItems)..where((i) => i.listId.equals(command.listId))).go();
          await (_db.delete(_db.shoppingLists)..where((l) => l.id.equals(command.listId))).go();
          await _outbox.deleteAllForList(command.listId);
        } else {
          await _outbox.delete(command.id);
        }
      });

  // ---- sync

  /// Applies a pull: replaces each given list and its items, removes [removeIds].
  Future<void> applyPull({required List<ShoppingListDto> upserts, required Set<String> removeIds}) =>
      _db.transaction(() async {
        for (final id in removeIds) {
          await (_db.delete(_db.shoppingItems)..where((i) => i.listId.equals(id))).go();
          await (_db.delete(_db.shoppingLists)..where((l) => l.id.equals(id))).go();
        }
        for (final l in upserts) {
          await _db.into(_db.shoppingLists).insertOnConflictUpdate(ShoppingListsCompanion.insert(
                id: l.id,
                name: l.name,
                householdId: Value(l.householdId),
                updatedAt: l.updatedAt,
              ));
          await (_db.delete(_db.shoppingItems)..where((i) => i.listId.equals(l.id))).go();
          for (final i in l.items) {
            await _db.into(_db.shoppingItems).insert(ShoppingItemsCompanion.insert(
                  id: i.id,
                  listId: l.id,
                  productName: i.productName,
                  quantity: i.quantity,
                  unit: i.unit,
                  isPurchased: Value(i.isPurchased),
                  notes: Value(i.notes),
                ));
          }
        }
      });
}

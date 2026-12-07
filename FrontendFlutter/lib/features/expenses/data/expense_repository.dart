import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/db/app_database.dart';
import '../../../core/sync/sync_ports.dart';
import '../../shopping/data/shopping_outbox.dart';
import '../api/expense_dto.dart';
import '../api/expense_sync_api.dart';
import 'expense_outbox.dart';

enum ExpenseState { synced, waiting, refused }

class ExpenseItem {
  const ExpenseItem({required this.expense, required this.state, this.command});

  final ExpenseRow expense;
  final ExpenseState state;

  /// The refused command, when [state] is [ExpenseState.refused].
  final ExpenseCommand? command;
}

/// Local expenses. Every edit changes the database and queues its command in one transaction, so what the user sees and
/// what will be sent can never disagree.
class ExpenseRepository {
  ExpenseRepository(this._db, this._outbox, this._shoppingOutbox, {Uuid? uuid, DateTime Function()? clock})
      : _uuid = uuid ?? const Uuid(),
        _clock = clock ?? (() => DateTime.now().toUtc());

  final AppDatabase _db;
  final ExpenseOutbox _outbox;
  final ShoppingOutbox _shoppingOutbox;
  final Uuid _uuid;
  final DateTime Function() _clock;

  static const categoryFood = 1;
  static const sourceManual = 1;
  static const sourceShoppingList = 2;

  // drift shares a watch stream between queries with identical SQL (and keeps the first one's tables), so each
  // 'something changed' stream needs SQL of its own.
  Stream<void> _changes() =>
      _db.customSelect("SELECT 'expenses'", readsFrom: {_db.expenseEntries, _db.expenseOutboxCommands}).watch();

  /// Newest first.
  Stream<List<ExpenseItem>> watchAll() => _changes().asyncMap((_) async {
        final rows = await (_db.select(_db.expenseEntries)
              ..orderBy([
                (e) => OrderingTerm(expression: e.expenseDate, mode: OrderingMode.desc),
                (e) => OrderingTerm(expression: e.createdAt, mode: OrderingMode.desc),
              ]))
            .get();
        final commands = await _outbox.all();
        return [
          for (final e in rows)
            () {
              final mine = commands.where((c) => c.expenseId == e.id).toList();
              final refused = mine.where((c) => c.status == ExpenseCommandStatus.rejected).firstOrNull;
              return ExpenseItem(
                expense: e,
                state: refused != null
                    ? ExpenseState.refused
                    : (mine.isNotEmpty ? ExpenseState.waiting : ExpenseState.synced),
                command: refused,
              );
            }(),
        ];
      });

  Future<Set<String>> allIds() async => {for (final e in await _db.select(_db.expenseEntries).get()) e.id};

  // ---- edits (offline)

  Future<String> log({
    required String householdId,
    required int amountCents,
    required String currency,
    required String expenseDate,
    required int category,
    String description = '',
  }) =>
      _db.transaction(() async {
        final id = _uuid.v4();
        final cleanCurrency = currency.trim().toUpperCase();
        final cleanDescription = description.trim();
        await _db.into(_db.expenseEntries).insert(ExpenseEntriesCompanion.insert(
              id: id,
              householdId: Value(householdId),
              amountCents: amountCents,
              currency: cleanCurrency,
              expenseDate: expenseDate,
              category: category,
              description: Value(cleanDescription),
              createdAt: _clock(),
            ));
        await _outbox.enqueue(type: ExpenseCommandType.logExpense, expenseId: id, payload: {
          'householdId': householdId,
          'amountCents': amountCents,
          'currency': cleanCurrency,
          'expenseDate': expenseDate,
          'category': category,
          'description': cleanDescription,
        });
        return id;
      });

  Future<void> delete(String expenseId) => _db.transaction(() async {
        final loggedOffline = await _outbox.expenseIdsLoggedOffline();
        await (_db.delete(_db.expenseEntries)..where((e) => e.id.equals(expenseId))).go();
        if (loggedOffline.contains(expenseId)) {
          // The server never heard of it: forget it instead of sending a log then a delete.
          await _outbox.deleteAllForExpense(expenseId);
        } else {
          await _outbox.enqueue(type: ExpenseCommandType.deleteExpense, expenseId: expenseId, payload: const {});
        }
      });

  /// "Bought, with an expense": ticks the shopping item and records the expense in one step, and queues the single
  /// purchase-with-expense request the server understands (the server records the expense with the same id).
  Future<String?> purchaseWithExpense({
    required String listId,
    required String itemId,
    required String? householdId,
    required int amountCents,
    required String currency,
    required String expenseDate,
    String? description,
  }) =>
      _db.transaction(() async {
        final item = await (_db.select(_db.shoppingItems)..where((i) => i.id.equals(itemId))).getSingleOrNull();
        if (item == null) return null;
        final id = _uuid.v4();
        final cleanCurrency = currency.trim().toUpperCase();
        final text = (description == null || description.trim().isEmpty)
            ? 'Purchased from shopping list: ${item.productName}'
            : description.trim();
        await (_db.update(_db.shoppingItems)..where((i) => i.id.equals(itemId)))
            .write(const ShoppingItemsCompanion(isPurchased: Value(true)));
        await _db.into(_db.expenseEntries).insert(ExpenseEntriesCompanion.insert(
              id: id,
              householdId: Value(householdId),
              amountCents: amountCents,
              currency: cleanCurrency,
              expenseDate: expenseDate,
              category: categoryFood,
              description: Value(text),
              sourceType: const Value(sourceShoppingList),
              sourceReferenceId: Value(itemId),
              createdAt: _clock(),
            ));
        await _shoppingOutbox.enqueue(
          type: ShoppingCommandType.purchaseWithExpense,
          listId: listId,
          itemId: itemId,
          payload: {
            'expenseId': id,
            'amountCents': amountCents,
            'currency': cleanCurrency,
            'expenseDate': expenseDate,
            'description': description?.trim().isEmpty ?? true ? null : description!.trim(),
          },
        );
        return id;
      });

  /// Dismissing a refused command. A refused log takes the local expense with it; a refused delete just goes (the
  /// expense is still on the server and comes back with the next pull).
  Future<void> dismiss(ExpenseCommand command) => _db.transaction(() async {
        if (command.type == ExpenseCommandType.logExpense) {
          await (_db.delete(_db.expenseEntries)..where((e) => e.id.equals(command.expenseId))).go();
          await _outbox.deleteAllForExpense(command.expenseId);
        } else {
          await _outbox.delete(command.id);
        }
      });

  // ---- sync

  Future<void> applyPull({required List<ExpenseDto> upserts, required Set<String> removeIds}) =>
      _db.transaction(() async {
        for (final id in removeIds) {
          await (_db.delete(_db.expenseEntries)..where((e) => e.id.equals(id))).go();
        }
        for (final e in upserts) {
          await _db.into(_db.expenseEntries).insertOnConflictUpdate(ExpenseEntriesCompanion.insert(
                id: e.id,
                householdId: Value(e.householdId),
                amountCents: e.amountCents,
                currency: e.currency,
                expenseDate: e.expenseDate,
                category: e.category,
                description: Value(e.description),
                sourceType: Value(e.sourceType),
                sourceReferenceId: Value(e.sourceReferenceId),
                createdAt: e.createdAt,
              ));
        }
      });
}

class ExpenseSyncResource implements SyncResource {
  ExpenseSyncResource(this._api, this._repository, this._outbox);

  final ExpenseSyncApi _api;
  final ExpenseRepository _repository;
  final ExpenseOutbox _outbox;

  @override
  String get kind => 'expenses';

  @override
  Future<PullBatch> fetchChanges(DateTime? changedSince) async => _toBatch(await _api.fetch(changedSince: changedSince));

  @override
  Future<PullBatch> fetchByIds(List<String> ids) async => _toBatch(await _api.fetch(ids: ids));

  /// Expenses recorded offline are unknown to the server until pushed; hiding them keeps the engine from treating them as
  /// "deleted on the server". (Expenses recorded through a shopping purchase are the shopping queue's business: they
  /// reach the server with that request, and the next pull simply confirms them.)
  @override
  Future<Set<String>> localIds() async =>
      (await _repository.allIds()).difference(await _outbox.expenseIdsLoggedOffline());

  @override
  Future<void> commit({required List<PullBatch> batches, required Set<String> removeIds}) async {
    final withCommands = await _outbox.expenseIdsWithCommands();
    await _repository.applyPull(
      // An expense with a queued command (for example a delete not sent yet) keeps the phone's view until it is sent.
      upserts: [
        for (final b in batches)
          for (final e in b.payload as List<ExpenseDto>)
            if (!withCommands.contains(e.id)) e,
      ],
      removeIds: removeIds.difference(withCommands),
    );
  }

  PullBatch _toBatch(ExpenseSyncPage page) => PullBatch(
        serverTime: page.serverTime,
        itemIds: [for (final e in page.items) e.id],
        liveIds: page.liveIds,
        payload: page.items,
      );
}

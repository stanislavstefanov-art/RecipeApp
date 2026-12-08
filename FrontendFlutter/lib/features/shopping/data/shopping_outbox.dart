import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_exceptions.dart';
import '../../../core/db/app_database.dart';

/// What an offline shopping edit does. Names are stored in the database; do not rename them.
enum ShoppingCommandType { createList, addItem, setPurchased, removeItem, deleteList, purchaseWithExpense }

enum ShoppingCommandStatus { pending, rejected }

class ShoppingCommand {
  const ShoppingCommand({
    required this.id,
    required this.type,
    required this.listId,
    required this.itemId,
    required this.payload,
    required this.idempotencyKey,
    required this.status,
    required this.errorMessage,
    required this.createdAt,
  });

  factory ShoppingCommand.fromRow(ShoppingOutboxRow r) => ShoppingCommand(
        id: r.id,
        type: ShoppingCommandType.values.byName(r.type),
        listId: r.listId,
        itemId: r.itemId,
        payload: jsonDecode(r.payload) as Map<String, dynamic>,
        idempotencyKey: r.idempotencyKey,
        status: ShoppingCommandStatus.values.byName(r.status),
        errorMessage: r.errorMessage,
        createdAt: r.createdAt.toUtc(),
      );

  final int id;
  final ShoppingCommandType type;
  final String listId;
  final String? itemId;
  final Map<String, dynamic> payload;
  final String idempotencyKey;
  final ShoppingCommandStatus status;
  final String? errorMessage;
  final DateTime createdAt;
}

class ShoppingOutbox {
  ShoppingOutbox(this._db, {DateTime Function()? clock, Uuid? uuid})
      : _clock = clock ?? (() => DateTime.now().toUtc()),
        _uuid = uuid ?? const Uuid();

  final AppDatabase _db;
  final DateTime Function() _clock;
  final Uuid _uuid;

  $ShoppingOutboxCommandsTable get _t => _db.shoppingOutboxCommands;

  Future<void> enqueue({
    required ShoppingCommandType type,
    required String listId,
    String? itemId,
    required Map<String, dynamic> payload,
  }) async {
    await _db.into(_t).insert(ShoppingOutboxCommandsCompanion.insert(
          type: type.name,
          listId: listId,
          itemId: Value(itemId),
          payload: jsonEncode(payload),
          idempotencyKey: _uuid.v4(),
          createdAt: _clock(),
        ));
  }

  Future<List<ShoppingCommand>> all() async =>
      _map(await (_db.select(_t)..orderBy([(c) => OrderingTerm(expression: c.id)])).get());

  Future<List<ShoppingCommand>> pending() async => _map(await (_db.select(_t)
        ..where((c) => c.status.equals(ShoppingCommandStatus.pending.name))
        ..orderBy([(c) => OrderingTerm(expression: c.id)]))
      .get());

  Stream<List<ShoppingCommand>> watchRejected() => (_db.select(_t)
        ..where((c) => c.status.equals(ShoppingCommandStatus.rejected.name))
        ..orderBy([(c) => OrderingTerm(expression: c.id)]))
      .watch()
      .map(_map);

  Stream<int> watchPendingCount() =>
      (_db.select(_t)..where((c) => c.status.equals(ShoppingCommandStatus.pending.name))).watch().map((rows) => rows.length);

  Future<void> reject(int id, String message) => (_db.update(_t)..where((c) => c.id.equals(id))).write(
        ShoppingOutboxCommandsCompanion(
          status: Value(ShoppingCommandStatus.rejected.name),
          errorMessage: Value(message),
        ),
      );

  /// Forgets the not-yet-sent [type] commands for one item. Bought/not-bought is a state, so only the last tap matters.
  Future<void> deletePendingFor(String itemId, ShoppingCommandType type) => (_db.delete(_t)
        ..where((c) =>
            c.itemId.equals(itemId) & c.type.equals(type.name) & c.status.equals(ShoppingCommandStatus.pending.name)))
      .go();

  Future<void> delete(int id) => (_db.delete(_t)..where((c) => c.id.equals(id))).go();

  Future<void> deleteAllForList(String listId) => (_db.delete(_t)..where((c) => c.listId.equals(listId))).go();

  Future<Set<String>> listIdsWithCommands() async {
    final query = _db.selectOnly(_t, distinct: true)..addColumns([_t.listId]);
    return {for (final row in await query.get()) row.read(_t.listId)!};
  }

  Future<Set<String>> listIdsCreatedOffline() async => {
        for (final c in await all())
          if (c.type == ShoppingCommandType.createList) c.listId,
      };

  Future<DateTime?> oldestPendingCreatedAt() async {
    final oldest = await (_db.select(_t)
          ..where((c) => c.status.equals(ShoppingCommandStatus.pending.name))
          ..orderBy([(c) => OrderingTerm(expression: c.createdAt)])
          ..limit(1))
        .getSingleOrNull();
    return oldest?.createdAt.toUtc();
  }

  List<ShoppingCommand> _map(List<ShoppingOutboxRow> rows) => [for (final r in rows) ShoppingCommand.fromRow(r)];
}

abstract interface class ShoppingSender {
  Future<void> send(ShoppingCommand command);
}

/// Replays shopping commands through the existing shopping-list endpoints. Creates and adds carry the command's
/// `Idempotency-Key` and the client-generated id, so a retried request never makes a second list or line.
class HttpShoppingSender implements ShoppingSender {
  HttpShoppingSender(this._client);

  final ApiClient _client;

  @override
  Future<void> send(ShoppingCommand c) async {
    final p = c.payload;
    final list = '/api/shopping-lists/${c.listId}';
    final key = {'Idempotency-Key': c.idempotencyKey};

    switch (c.type) {
      case ShoppingCommandType.createList:
        await _client.postJson('/api/shopping-lists', {
          'id': c.listId,
          'name': p['name'],
          'householdId': p['householdId'],
        }, headers: key);
      case ShoppingCommandType.addItem:
        await _client.postJson('$list/items/manual', {
          'id': c.itemId,
          'productName': p['name'],
          'quantity': p['quantity'],
          'unit': p['unit'],
        }, headers: key);
      case ShoppingCommandType.setPurchased:
        await _client.postJson('$list/items/${c.itemId}/${p['purchased'] == true ? 'purchase' : 'pending'}', const {});
      case ShoppingCommandType.purchaseWithExpense:
        await _client.postJson('$list/items/${c.itemId}/purchase-with-expense', {
          'amount': (p['amountCents'] as int) / 100,
          'currency': p['currency'],
          'expenseDate': p['expenseDate'],
          'description': p['description'],
          'expenseId': p['expenseId'],
        }, headers: key);
      case ShoppingCommandType.removeItem:
        await _client.deleteJson('$list/items/${c.itemId}');
      case ShoppingCommandType.deleteList:
        await _client.deleteJson(list);
    }
  }
}

class ShoppingPushResult {
  const ShoppingPushResult({this.sent = 0, this.rejected = 0, this.drainedListIds = const {}});

  final int sent;
  final int rejected;

  /// Lists that had a command accepted and have nothing left queued; the pull refreshes them explicitly.
  final Set<String> drainedListIds;
}

/// Replays the shopping outbox. Failures that mean "try later" (offline, 401, 5xx) are rethrown to the sync engine
/// and leave the command pending. A 404 on something that only removes or flips state means it is already done.
class ShoppingPusher {
  ShoppingPusher(this._outbox, this._sender);

  final ShoppingOutbox _outbox;
  final ShoppingSender _sender;

  static const _idempotentOnMissing = {
    ShoppingCommandType.setPurchased,
    ShoppingCommandType.removeItem,
    ShoppingCommandType.deleteList,
  };

  Future<ShoppingPushResult> push() async {
    final blocked = <String>{
      for (final c in await _outbox.all())
        if (c.status == ShoppingCommandStatus.rejected) c.listId,
    };
    final succeeded = <String>{};
    var sent = 0;
    var rejected = 0;

    for (final command in await _outbox.pending()) {
      if (blocked.contains(command.listId)) continue;
      try {
        await _sender.send(command);
        await _outbox.delete(command.id);
        succeeded.add(command.listId);
        sent++;
      } on ApiProblemException catch (e) {
        if (e.statusCode >= 500) rethrow;
        if (e.statusCode == 404 && _idempotentOnMissing.contains(command.type)) {
          await _outbox.delete(command.id);
          succeeded.add(command.listId);
          continue;
        }
        blocked.add(command.listId);
        await _outbox.reject(command.id, _message(e));
        rejected++;
      }
    }

    final remaining = await _outbox.listIdsWithCommands();
    return ShoppingPushResult(sent: sent, rejected: rejected, drainedListIds: succeeded.difference(remaining));
  }

  static String _message(ApiProblemException e) =>
      e.validationErrors.isNotEmpty ? e.validationErrors.values.first.first : (e.detail ?? 'HTTP ${e.statusCode}');
}

import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_exceptions.dart';
import '../../../core/db/app_database.dart';

/// Names are stored in the database; do not rename them.
enum ExpenseCommandType { logExpense, deleteExpense }

enum ExpenseCommandStatus { pending, rejected }

class ExpenseCommand {
  const ExpenseCommand({
    required this.id,
    required this.type,
    required this.expenseId,
    required this.payload,
    required this.idempotencyKey,
    required this.status,
    required this.errorMessage,
    required this.createdAt,
  });

  factory ExpenseCommand.fromRow(ExpenseOutboxRow r) => ExpenseCommand(
        id: r.id,
        type: ExpenseCommandType.values.byName(r.type),
        expenseId: r.expenseId,
        payload: jsonDecode(r.payload) as Map<String, dynamic>,
        idempotencyKey: r.idempotencyKey,
        status: ExpenseCommandStatus.values.byName(r.status),
        errorMessage: r.errorMessage,
        createdAt: r.createdAt.toUtc(),
      );

  final int id;
  final ExpenseCommandType type;
  final String expenseId;
  final Map<String, dynamic> payload;
  final String idempotencyKey;
  final ExpenseCommandStatus status;
  final String? errorMessage;
  final DateTime createdAt;
}

class ExpenseOutbox {
  ExpenseOutbox(this._db, {DateTime Function()? clock, Uuid? uuid})
      : _clock = clock ?? (() => DateTime.now().toUtc()),
        _uuid = uuid ?? const Uuid();

  final AppDatabase _db;
  final DateTime Function() _clock;
  final Uuid _uuid;

  $ExpenseOutboxCommandsTable get _t => _db.expenseOutboxCommands;

  Future<void> enqueue({
    required ExpenseCommandType type,
    required String expenseId,
    required Map<String, dynamic> payload,
  }) async {
    await _db.into(_t).insert(ExpenseOutboxCommandsCompanion.insert(
          type: type.name,
          expenseId: expenseId,
          payload: jsonEncode(payload),
          idempotencyKey: _uuid.v4(),
          createdAt: _clock(),
        ));
  }

  Future<List<ExpenseCommand>> all() async =>
      _map(await (_db.select(_t)..orderBy([(c) => OrderingTerm(expression: c.id)])).get());

  Future<List<ExpenseCommand>> pending() async => _map(await (_db.select(_t)
        ..where((c) => c.status.equals(ExpenseCommandStatus.pending.name))
        ..orderBy([(c) => OrderingTerm(expression: c.id)]))
      .get());

  Stream<List<ExpenseCommand>> watchRejected() => (_db.select(_t)
        ..where((c) => c.status.equals(ExpenseCommandStatus.rejected.name))
        ..orderBy([(c) => OrderingTerm(expression: c.id)]))
      .watch()
      .map(_map);

  Future<void> reject(int id, String message) => (_db.update(_t)..where((c) => c.id.equals(id))).write(
        ExpenseOutboxCommandsCompanion(
          status: Value(ExpenseCommandStatus.rejected.name),
          errorMessage: Value(message),
        ),
      );

  Future<void> delete(int id) => (_db.delete(_t)..where((c) => c.id.equals(id))).go();

  Future<void> deleteAllForExpense(String expenseId) =>
      (_db.delete(_t)..where((c) => c.expenseId.equals(expenseId))).go();

  Future<Set<String>> expenseIdsWithCommands() async {
    final query = _db.selectOnly(_t, distinct: true)..addColumns([_t.expenseId]);
    return {for (final row in await query.get()) row.read(_t.expenseId)!};
  }

  Future<Set<String>> expenseIdsLoggedOffline() async => {
        for (final c in await all())
          if (c.type == ExpenseCommandType.logExpense) c.expenseId,
      };

  Future<DateTime?> oldestPendingCreatedAt() async {
    final oldest = await (_db.select(_t)
          ..where((c) => c.status.equals(ExpenseCommandStatus.pending.name))
          ..orderBy([(c) => OrderingTerm(expression: c.createdAt)])
          ..limit(1))
        .getSingleOrNull();
    return oldest?.createdAt.toUtc();
  }

  List<ExpenseCommand> _map(List<ExpenseOutboxRow> rows) => [for (final r in rows) ExpenseCommand.fromRow(r)];
}

abstract interface class ExpenseSender {
  Future<void> send(ExpenseCommand command);
}

class HttpExpenseSender implements ExpenseSender {
  HttpExpenseSender(this._client);

  final ApiClient _client;

  @override
  Future<void> send(ExpenseCommand c) async {
    switch (c.type) {
      case ExpenseCommandType.logExpense:
        final p = c.payload;
        await _client.postJson('/api/expenses', {
          'id': c.expenseId,
          'amount': (p['amountCents'] as int) / 100,
          'currency': p['currency'],
          'expenseDate': p['expenseDate'],
          'category': p['category'],
          'description': p['description'],
          'sourceType': 1,
          'sourceReferenceId': null,
          'householdId': p['householdId'],
        }, headers: {'Idempotency-Key': c.idempotencyKey});
      case ExpenseCommandType.deleteExpense:
        await _client.deleteJson('/api/expenses/${c.expenseId}');
    }
  }
}

class ExpensePushResult {
  const ExpensePushResult({this.sent = 0, this.rejected = 0});

  final int sent;
  final int rejected;
}

/// Replays the expense queue. Offline, 401 and 5xx are rethrown to the sync engine and leave the command pending; a 404
/// on a delete means it is already gone; any other refusal is parked with the reason until dismissed.
class ExpensePusher {
  ExpensePusher(this._outbox, this._sender);

  final ExpenseOutbox _outbox;
  final ExpenseSender _sender;

  Future<ExpensePushResult> push() async {
    final blocked = <String>{
      for (final c in await _outbox.all())
        if (c.status == ExpenseCommandStatus.rejected) c.expenseId,
    };
    var sent = 0;
    var rejected = 0;

    for (final command in await _outbox.pending()) {
      if (blocked.contains(command.expenseId)) continue;
      try {
        await _sender.send(command);
        await _outbox.delete(command.id);
        sent++;
      } on ApiProblemException catch (e) {
        if (e.statusCode >= 500) rethrow;
        if (e.statusCode == 404 && command.type == ExpenseCommandType.deleteExpense) {
          await _outbox.delete(command.id);
          continue;
        }
        blocked.add(command.expenseId);
        await _outbox.reject(
          command.id,
          e.validationErrors.isNotEmpty ? e.validationErrors.values.first.first : (e.detail ?? 'HTTP ${e.statusCode}'),
        );
        rejected++;
      }
    }
    return ExpensePushResult(sent: sent, rejected: rejected);
  }
}

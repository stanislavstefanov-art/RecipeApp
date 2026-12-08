import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_exceptions.dart';
import '../../../core/db/app_database.dart';

/// Names are stored in the database; do not rename them.
enum CookingLogCommandType { logEntry, deleteEntry }

enum CookingLogCommandStatus { pending, rejected }

class CookingLogCommand {
  const CookingLogCommand({
    required this.id,
    required this.type,
    required this.entryId,
    required this.payload,
    required this.idempotencyKey,
    required this.status,
    required this.errorMessage,
    required this.createdAt,
  });

  factory CookingLogCommand.fromRow(CookingLogOutboxRow r) => CookingLogCommand(
        id: r.id,
        type: CookingLogCommandType.values.byName(r.type),
        entryId: r.entryId,
        payload: jsonDecode(r.payload) as Map<String, dynamic>,
        idempotencyKey: r.idempotencyKey,
        status: CookingLogCommandStatus.values.byName(r.status),
        errorMessage: r.errorMessage,
        createdAt: r.createdAt.toUtc(),
      );

  final int id;
  final CookingLogCommandType type;
  final String entryId;
  final Map<String, dynamic> payload;
  final String idempotencyKey;
  final CookingLogCommandStatus status;
  final String? errorMessage;
  final DateTime createdAt;
}

class CookingLogOutbox {
  CookingLogOutbox(this._db, {DateTime Function()? clock, Uuid? uuid})
      : _clock = clock ?? (() => DateTime.now().toUtc()),
        _uuid = uuid ?? const Uuid();

  final AppDatabase _db;
  final DateTime Function() _clock;
  final Uuid _uuid;

  $CookingLogOutboxCommandsTable get _t => _db.cookingLogOutboxCommands;

  Future<void> enqueue({
    required CookingLogCommandType type,
    required String entryId,
    required Map<String, dynamic> payload,
  }) async {
    await _db.into(_t).insert(CookingLogOutboxCommandsCompanion.insert(
          type: type.name,
          entryId: entryId,
          payload: jsonEncode(payload),
          idempotencyKey: _uuid.v4(),
          createdAt: _clock(),
        ));
  }

  Future<List<CookingLogCommand>> all() async =>
      _map(await (_db.select(_t)..orderBy([(c) => OrderingTerm(expression: c.id)])).get());

  Future<List<CookingLogCommand>> pending() async => _map(await (_db.select(_t)
        ..where((c) => c.status.equals(CookingLogCommandStatus.pending.name))
        ..orderBy([(c) => OrderingTerm(expression: c.id)]))
      .get());

  Future<void> reject(int id, String message) => (_db.update(_t)..where((c) => c.id.equals(id))).write(
        CookingLogOutboxCommandsCompanion(
          status: Value(CookingLogCommandStatus.rejected.name),
          errorMessage: Value(message),
        ),
      );

  Future<void> delete(int id) => (_db.delete(_t)..where((c) => c.id.equals(id))).go();

  Future<void> deleteAllForEntry(String entryId) => (_db.delete(_t)..where((c) => c.entryId.equals(entryId))).go();

  Future<Set<String>> entryIdsWithCommands() async {
    final query = _db.selectOnly(_t, distinct: true)..addColumns([_t.entryId]);
    return {for (final row in await query.get()) row.read(_t.entryId)!};
  }

  Future<Set<String>> entryIdsLoggedOffline() async => {
        for (final c in await all())
          if (c.type == CookingLogCommandType.logEntry) c.entryId,
      };

  Future<DateTime?> oldestPendingCreatedAt() async {
    final oldest = await (_db.select(_t)
          ..where((c) => c.status.equals(CookingLogCommandStatus.pending.name))
          ..orderBy([(c) => OrderingTerm(expression: c.createdAt)])
          ..limit(1))
        .getSingleOrNull();
    return oldest?.createdAt.toUtc();
  }

  List<CookingLogCommand> _map(List<CookingLogOutboxRow> rows) => [for (final r in rows) CookingLogCommand.fromRow(r)];
}

abstract interface class CookingLogSender {
  Future<void> send(CookingLogCommand command);
}

class HttpCookingLogSender implements CookingLogSender {
  HttpCookingLogSender(this._client);

  final ApiClient _client;

  @override
  Future<void> send(CookingLogCommand c) async {
    switch (c.type) {
      case CookingLogCommandType.logEntry:
        final p = c.payload;
        await _client.postJson('/api/cooking-log', {
          'id': c.entryId,
          'recipeId': p['recipeId'],
          'cookedOn': p['cookedOn'],
          'servings': p['servings'],
          'notes': p['notes'],
          'preparedByPersonIds': p['preparedByPersonIds'],
        }, headers: {'Idempotency-Key': c.idempotencyKey});
      case CookingLogCommandType.deleteEntry:
        await _client.deleteJson('/api/cooking-log/${c.entryId}');
    }
  }
}

class CookingLogPushResult {
  const CookingLogPushResult({this.sent = 0, this.rejected = 0});

  final int sent;
  final int rejected;
}

/// Replays the cooking-log queue. Offline, 401 and 5xx are rethrown to the sync engine and leave the command pending;
/// a 404 on a delete means it is already gone; any other refusal is parked with the reason until dismissed.
class CookingLogPusher {
  CookingLogPusher(this._outbox, this._sender);

  final CookingLogOutbox _outbox;
  final CookingLogSender _sender;

  Future<CookingLogPushResult> push() async {
    final blocked = <String>{
      for (final c in await _outbox.all())
        if (c.status == CookingLogCommandStatus.rejected) c.entryId,
    };
    var sent = 0;
    var rejected = 0;

    for (final command in await _outbox.pending()) {
      if (blocked.contains(command.entryId)) continue;
      try {
        await _sender.send(command);
        await _outbox.delete(command.id);
        sent++;
      } on ApiProblemException catch (e) {
        if (e.statusCode >= 500) rethrow;
        if (e.statusCode == 404 && command.type == CookingLogCommandType.deleteEntry) {
          await _outbox.delete(command.id);
          continue;
        }
        blocked.add(command.entryId);
        await _outbox.reject(
          command.id,
          e.validationErrors.isNotEmpty ? e.validationErrors.values.first.first : (e.detail ?? 'HTTP ${e.statusCode}'),
        );
        rejected++;
      }
    }
    return CookingLogPushResult(sent: sent, rejected: rejected);
  }
}

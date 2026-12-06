import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../db/app_database.dart';
import 'outbox_command.dart';

/// The queue of offline edits. Commands replay in `id` order; one that cannot be applied is parked (never
/// dropped) and blocks later commands for the same recipe until the user resolves it.
class OutboxRepository {
  OutboxRepository(this._db, {DateTime Function()? clock, Uuid? uuid})
      : _clock = clock ?? (() => DateTime.now().toUtc()),
        _uuid = uuid ?? const Uuid();

  final AppDatabase _db;
  final DateTime Function() _clock;
  final Uuid _uuid;

  $OutboxCommandsTable get _t => _db.outboxCommands;

  Future<int> enqueue({
    required OutboxType type,
    required String recipeId,
    String? targetId,
    required Map<String, dynamic> payload,
  }) =>
      _db.into(_t).insert(OutboxCommandsCompanion.insert(
            type: type.name,
            recipeId: recipeId,
            targetId: Value(targetId),
            payload: jsonEncode(payload),
            idempotencyKey: _uuid.v4(),
            createdAt: _clock(),
          ));

  Future<List<OutboxCommand>> all() async => _map(await (_db.select(_t)..orderBy([(c) => OrderingTerm(expression: c.id)])).get());

  Future<List<OutboxCommand>> pending() async => _map(await (_db.select(_t)
        ..where((c) => c.status.equals(OutboxStatus.pending.name))
        ..orderBy([(c) => OrderingTerm(expression: c.id)]))
      .get());

  Stream<List<OutboxCommand>> watchParked() => (_db.select(_t)
        ..where((c) => c.status.equals(OutboxStatus.pending.name).not())
        ..orderBy([(c) => OrderingTerm(expression: c.id)]))
      .watch()
      .map(_map);

  /// The newest command (any status) in an edit chain: same recipe, type and target.
  Future<OutboxCommand?> lastInChain(String recipeId, OutboxType type, String? targetId) async {
    final query = _db.select(_t)
      ..where((c) => c.recipeId.equals(recipeId) & c.type.equals(type.name) & _targetIs(c, targetId))
      ..orderBy([(c) => OrderingTerm(expression: c.id, mode: OrderingMode.desc)])
      ..limit(1);
    final row = await query.getSingleOrNull();
    return row == null ? null : OutboxCommand.fromRow(row);
  }

  Future<void> markSent(int id) async {
    final row = await (_db.select(_t)..where((c) => c.id.equals(id))).getSingleOrNull();
    if (row == null || row.firstSentAt != null) return;
    await (_db.update(_t)..where((c) => c.id.equals(id))).write(OutboxCommandsCompanion(firstSentAt: Value(_clock())));
  }

  Future<void> park(
    int id,
    OutboxStatus status, {
    String? errorCode,
    String? errorMessage,
    Map<String, dynamic>? snapshot,
  }) =>
      (_db.update(_t)..where((c) => c.id.equals(id))).write(OutboxCommandsCompanion(
        status: Value(status.name),
        errorCode: Value(errorCode),
        errorMessage: Value(errorMessage),
        serverSnapshot: Value(snapshot == null ? null : jsonEncode(snapshot)),
      ));

  /// Puts a parked command back in the queue (optionally with a new payload) and clears its error.
  Future<void> requeue(int id, {Map<String, dynamic>? payload}) =>
      (_db.update(_t)..where((c) => c.id.equals(id))).write(OutboxCommandsCompanion(
        status: Value(OutboxStatus.pending.name),
        errorCode: const Value(null),
        errorMessage: const Value(null),
        serverSnapshot: const Value(null),
        payload: payload == null ? const Value.absent() : Value(jsonEncode(payload)),
      ));

  /// The recipe no longer exists on the server: every queued command for it becomes `rejected`.
  Future<void> rejectAllForRecipe(String recipeId, {required String errorCode, required String errorMessage}) =>
      (_db.update(_t)..where((c) => c.recipeId.equals(recipeId) & c.status.equals(OutboxStatus.pending.name)))
          .write(OutboxCommandsCompanion(
        status: Value(OutboxStatus.rejected.name),
        errorCode: Value(errorCode),
        errorMessage: Value(errorMessage),
      ));

  Future<void> delete(int id) => (_db.delete(_t)..where((c) => c.id.equals(id))).go();

  Future<void> deleteAllForRecipe(String recipeId) => (_db.delete(_t)..where((c) => c.recipeId.equals(recipeId))).go();

  Future<void> deleteChain(String recipeId, OutboxType type, String? targetId) =>
      (_db.delete(_t)..where((c) => c.recipeId.equals(recipeId) & c.type.equals(type.name) & _targetIs(c, targetId))).go();

  Future<Set<String>> recipeIdsWithCommands() async {
    final query = _db.selectOnly(_t, distinct: true)..addColumns([_t.recipeId]);
    return {for (final row in await query.get()) row.read(_t.recipeId)!};
  }

  Future<DateTime?> oldestPendingCreatedAt() async {
    final oldest = await (_db.select(_t)
          ..where((c) => c.status.equals(OutboxStatus.pending.name))
          ..orderBy([(c) => OrderingTerm(expression: c.createdAt)])
          ..limit(1))
        .getSingleOrNull();
    return oldest?.createdAt.toUtc();
  }

  Stream<OutboxCounts> watchCounts() => _db.select(_t).watch().map((rows) {
        final pending = rows.where((r) => r.status == OutboxStatus.pending.name).length;
        return OutboxCounts(pending: pending, parked: rows.length - pending);
      });

  Stream<Map<String, RecipeOutboxState>> watchRecipeStates() => _db.select(_t).watch().map((rows) {
        final states = <String, RecipeOutboxState>{};
        for (final r in rows) {
          final parked = r.status != OutboxStatus.pending.name;
          if (parked) {
            states[r.recipeId] = RecipeOutboxState.needsAttention;
          } else {
            states.putIfAbsent(r.recipeId, () => RecipeOutboxState.waiting);
          }
        }
        return states;
      });

  Expression<bool> _targetIs($OutboxCommandsTable c, String? targetId) =>
      targetId == null ? c.targetId.isNull() : c.targetId.equals(targetId);

  List<OutboxCommand> _map(List<OutboxRow> rows) => [for (final r in rows) OutboxCommand.fromRow(r)];
}

import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_exceptions.dart';
import '../../../core/db/app_database.dart';

/// Names are stored in the database; do not rename them.
enum MealPlanCommandType { removeEntry, swapEntries, deletePlan, addEntry, createPlan, updateAssignment }

enum MealPlanCommandStatus { pending, rejected }

class MealPlanCommand {
  const MealPlanCommand({
    required this.id,
    required this.type,
    required this.planId,
    required this.payload,
    required this.idempotencyKey,
    required this.status,
    required this.errorMessage,
    required this.createdAt,
  });

  factory MealPlanCommand.fromRow(MealPlanOutboxRow r) => MealPlanCommand(
        id: r.id,
        type: MealPlanCommandType.values.byName(r.type),
        planId: r.planId,
        payload: jsonDecode(r.payload) as Map<String, dynamic>,
        idempotencyKey: r.idempotencyKey,
        status: MealPlanCommandStatus.values.byName(r.status),
        errorMessage: r.errorMessage,
        createdAt: r.createdAt.toUtc(),
      );

  final int id;
  final MealPlanCommandType type;
  final String planId;
  final Map<String, dynamic> payload;
  final String idempotencyKey;
  final MealPlanCommandStatus status;
  final String? errorMessage;
  final DateTime createdAt;
}

class MealPlanOutbox {
  MealPlanOutbox(this._db, {DateTime Function()? clock, Uuid? uuid})
      : _clock = clock ?? (() => DateTime.now().toUtc()),
        _uuid = uuid ?? const Uuid();

  final AppDatabase _db;
  final DateTime Function() _clock;
  final Uuid _uuid;

  $MealPlanOutboxCommandsTable get _t => _db.mealPlanOutboxCommands;

  Future<void> enqueue({
    required MealPlanCommandType type,
    required String planId,
    required Map<String, dynamic> payload,
  }) async {
    await _db.into(_t).insert(MealPlanOutboxCommandsCompanion.insert(
          type: type.name,
          planId: planId,
          payload: jsonEncode(payload),
          idempotencyKey: _uuid.v4(),
          createdAt: _clock(),
        ));
  }

  Future<List<MealPlanCommand>> all() async =>
      _map(await (_db.select(_t)..orderBy([(c) => OrderingTerm(expression: c.id)])).get());

  Future<List<MealPlanCommand>> pending() async => _map(await (_db.select(_t)
        ..where((c) => c.status.equals(MealPlanCommandStatus.pending.name))
        ..orderBy([(c) => OrderingTerm(expression: c.id)]))
      .get());

  Stream<List<MealPlanCommand>> watchRejected() => (_db.select(_t)
        ..where((c) => c.status.equals(MealPlanCommandStatus.rejected.name))
        ..orderBy([(c) => OrderingTerm(expression: c.id)]))
      .watch()
      .map(_map);

  Future<void> reject(int id, String message) => (_db.update(_t)..where((c) => c.id.equals(id))).write(
        MealPlanOutboxCommandsCompanion(
          status: Value(MealPlanCommandStatus.rejected.name),
          errorMessage: Value(message),
        ),
      );

  Future<void> delete(int id) => (_db.delete(_t)..where((c) => c.id.equals(id))).go();

  Future<void> deleteAllForPlan(String planId) => (_db.delete(_t)..where((c) => c.planId.equals(planId))).go();

  Future<Set<String>> planIdsWithCommands() async {
    final query = _db.selectOnly(_t, distinct: true)..addColumns([_t.planId]);
    return {for (final row in await query.get()) row.read(_t.planId)!};
  }

  Future<Set<String>> planIdsCreatedOffline() async => {
        for (final c in await all())
          if (c.type == MealPlanCommandType.createPlan) c.planId,
      };

  Future<DateTime?> oldestPendingCreatedAt() async {
    final oldest = await (_db.select(_t)
          ..where((c) => c.status.equals(MealPlanCommandStatus.pending.name))
          ..orderBy([(c) => OrderingTerm(expression: c.createdAt)])
          ..limit(1))
        .getSingleOrNull();
    return oldest?.createdAt.toUtc();
  }

  List<MealPlanCommand> _map(List<MealPlanOutboxRow> rows) => [for (final r in rows) MealPlanCommand.fromRow(r)];
}

abstract interface class MealPlanSender {
  Future<void> send(MealPlanCommand command);
}

class HttpMealPlanSender implements MealPlanSender {
  HttpMealPlanSender(this._client);

  final ApiClient _client;

  @override
  Future<void> send(MealPlanCommand c) async {
    final plan = '/api/meal-plans/${c.planId}';
    switch (c.type) {
      case MealPlanCommandType.createPlan:
        await _client.postJson('/api/meal-plans', {
          'id': c.planId,
          'name': c.payload['name'],
          'householdId': c.payload['householdId'],
        }, headers: {'Idempotency-Key': c.idempotencyKey});
      case MealPlanCommandType.updateAssignment:
        final a = c.payload;
        await _client.putJson('$plan/entries/${a['entryId']}/assignments', {
          'personId': a['personId'],
          'assignedRecipeId': a['assignedRecipeId'],
          'recipeVariationId': a['recipeVariationId'],
          'portionMultiplier': a['portionMultiplier'],
          'notes': a['notes'],
        });
      case MealPlanCommandType.removeEntry:
        await _client.deleteJson('$plan/entries/${c.payload['entryId']}');
      case MealPlanCommandType.swapEntries:
        await _client.postJson(
          '$plan/entries/swap',
          {'entryAId': c.payload['entryAId'], 'entryBId': c.payload['entryBId']},
          headers: {'Idempotency-Key': c.idempotencyKey},
        );
      case MealPlanCommandType.deletePlan:
        await _client.deleteJson(plan);
      case MealPlanCommandType.addEntry:
        final p = c.payload;
        await _client.postJson('$plan/entries', {
          'id': p['entryId'],
          'recipeId': p['recipeId'],
          'plannedDate': p['plannedDate'],
          'mealType': p['mealType'],
          'scope': 1,
          'assignments': [
            for (final personId in p['personIds'] as List)
              {
                'personId': personId,
                'assignedRecipeId': p['recipeId'],
                'recipeVariationId': null,
                'portionMultiplier': 1,
                'notes': null,
              },
          ],
        }, headers: {'Idempotency-Key': c.idempotencyKey});
    }
  }
}

class MealPlanPushResult {
  const MealPlanPushResult({this.sent = 0, this.rejected = 0});

  final int sent;
  final int rejected;
}

/// Replays the meal plan queue. Offline, 401 and 5xx are rethrown to the sync engine and leave the command pending; a
/// 404 on a removal, a plan delete or an assignment edit means the meal is already gone; any other refusal (including a swap whose meals no
/// longer exist) is parked with the reason until dismissed.
class MealPlanPusher {
  MealPlanPusher(this._outbox, this._sender);

  final MealPlanOutbox _outbox;
  final MealPlanSender _sender;

  static const _idempotentOnMissing = {
    MealPlanCommandType.removeEntry,
    MealPlanCommandType.deletePlan,
    MealPlanCommandType.updateAssignment,
  };

  Future<MealPlanPushResult> push() async {
    final blocked = <String>{
      for (final c in await _outbox.all())
        if (c.status == MealPlanCommandStatus.rejected) c.planId,
    };
    var sent = 0;
    var rejected = 0;

    for (final command in await _outbox.pending()) {
      if (blocked.contains(command.planId)) continue;
      try {
        await _sender.send(command);
        await _outbox.delete(command.id);
        sent++;
      } on ApiProblemException catch (e) {
        if (e.statusCode >= 500) rethrow;
        if (e.statusCode == 404 && _idempotentOnMissing.contains(command.type)) {
          await _outbox.delete(command.id);
          continue;
        }
        blocked.add(command.planId);
        await _outbox.reject(
          command.id,
          e.validationErrors.isNotEmpty ? e.validationErrors.values.first.first : (e.detail ?? 'HTTP ${e.statusCode}'),
        );
        rejected++;
      }
    }
    return MealPlanPushResult(sent: sent, rejected: rejected);
  }
}

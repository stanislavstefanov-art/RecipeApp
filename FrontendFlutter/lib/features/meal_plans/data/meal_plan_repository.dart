import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/db/app_database.dart';
import '../api/meal_plan_dto.dart';
import 'meal_plan_outbox.dart';

class MealPlanSummary {
  const MealPlanSummary({required this.plan, required this.entryCount, this.firstDate, this.lastDate});

  final MealPlanRow plan;
  final int entryCount;

  /// `yyyy-MM-dd`, null when the plan has no meals.
  final String? firstDate;
  final String? lastDate;
}

class MealPlanDetail {
  const MealPlanDetail({required this.plan, required this.entries});

  final MealPlanRow plan;

  /// By date, then meal type (breakfast, lunch, dinner, snack).
  final List<MealPlanEntryRow> entries;
}

/// A meal planned for a day, and whether its recipe is on the phone (only then can cooking mode open).
class PlannedMeal {
  const PlannedMeal({required this.entry, required this.recipeHere});

  final MealPlanEntryRow entry;
  final bool recipeHere;
}

/// Local meal plans. Every edit changes the database and queues its command in one transaction, so what the user sees
/// and what will be sent can never disagree. Plans can be created on the phone, filled with meals, and have meals removed or
/// swapped, or be deleted.
class MealPlanRepository {
  MealPlanRepository(this._db, this._outbox);

  static const _uuid = Uuid();

  final AppDatabase _db;
  final MealPlanOutbox _outbox;

  // drift shares a watch stream between queries with identical SQL (and keeps the first one's tables), so each
  // 'something changed' stream needs SQL of its own.
  Stream<void> _changes() =>
      _db.customSelect("SELECT 'meal_plans'", readsFrom: {_db.mealPlans, _db.mealPlanEntries}).watch();

  Stream<List<MealPlanSummary>> watchPlans() => _changes().asyncMap((_) async {
        final plans = await (_db.select(_db.mealPlans)..orderBy([(p) => OrderingTerm(expression: p.name)])).get();
        final entries = await _db.select(_db.mealPlanEntries).get();
        return [
          for (final p in plans)
            () {
              final dates = [for (final e in entries) if (e.planId == p.id) e.plannedDate]..sort();
              return MealPlanSummary(
                plan: p,
                entryCount: dates.length,
                firstDate: dates.isEmpty ? null : dates.first,
                lastDate: dates.isEmpty ? null : dates.last,
              );
            }(),
        ];
      });

  /// Every plan's meals on [date] (`yyyy-MM-dd`), breakfast first.
  Stream<List<PlannedMeal>> watchOn(String date) => _db
      .customSelect("SELECT 'meals_on_day'", readsFrom: {_db.mealPlanEntries, _db.recipes})
      .watch()
      .asyncMap((_) async {
        final entries = await (_db.select(_db.mealPlanEntries)..where((e) => e.plannedDate.equals(date))).get();
        entries.sort((a, b) => a.mealType.compareTo(b.mealType));
        final ids = {for (final e in entries) e.recipeId};
        final here = ids.isEmpty
            ? const <String>{}
            : {for (final r in await (_db.select(_db.recipes)..where((r) => r.id.isIn(ids))).get()) r.id};
        return [for (final e in entries) PlannedMeal(entry: e, recipeHere: here.contains(e.recipeId))];
      });

  Stream<MealPlanDetail?> watchDetail(String planId) => _changes().asyncMap((_) async {
        final plan = await (_db.select(_db.mealPlans)..where((p) => p.id.equals(planId))).getSingleOrNull();
        if (plan == null) return null;
        final entries = await (_db.select(_db.mealPlanEntries)..where((e) => e.planId.equals(planId))).get();
        entries.sort((a, b) {
          final byDate = a.plannedDate.compareTo(b.plannedDate);
          return byDate != 0 ? byDate : a.mealType.compareTo(b.mealType);
        });
        return MealPlanDetail(plan: plan, entries: entries);
      });

  /// Who eats what at one meal; empty for a meal stored before assignments were kept.
  static List<MealPlanAssignment> assignmentsOf(MealPlanEntryRow e) => [
        for (final a in jsonDecode(e.assignments) as List) MealPlanAssignment.fromJson(a as Map<String, dynamic>),
      ];

  Future<Set<String>> allIds() async => {for (final p in await _db.select(_db.mealPlans).get()) p.id};

  // ---- edits (offline)

  /// A new, empty plan with a client-chosen id, usable at once; the server creates it with that id when it next syncs.
  Future<String> createPlan({required String name, required String householdId}) => _db.transaction(() async {
        final id = _uuid.v4();
        await _db.into(_db.mealPlans).insert(MealPlansCompanion.insert(
              id: id,
              name: name.trim(),
              householdId: Value(householdId),
              updatedAt: DateTime.now().toUtc(),
            ));
        await _outbox.enqueue(
          type: MealPlanCommandType.createPlan,
          planId: id,
          payload: {'name': name.trim(), 'householdId': householdId},
        );
        return id;
      });

  Future<void> removeEntry(String planId, String entryId) => _db.transaction(() async {
        final exists = await (_db.select(_db.mealPlanEntries)..where((e) => e.id.equals(entryId))).getSingleOrNull();
        if (exists == null) return;
        await (_db.delete(_db.mealPlanEntries)..where((e) => e.id.equals(entryId))).go();
        await _outbox.enqueue(type: MealPlanCommandType.removeEntry, planId: planId, payload: {'entryId': entryId});
      });

  /// Plans a meal for the chosen people. Returns false (and changes nothing) when one of them already has a meal in
  /// that slot, which the server would refuse too.
  Future<bool> addEntry({
    required String planId,
    required String recipeId,
    required String recipeName,
    required String plannedDate,
    required int mealType,
    required List<String> personIds,
    required List<String> personNames,
  }) =>
      _db.transaction(() async {
        final taken = await (_db.select(_db.mealPlanEntries)
              ..where((e) => e.planId.equals(planId) & e.plannedDate.equals(plannedDate) & e.mealType.equals(mealType)))
            .get();
        for (final e in taken) {
          if (e.personIds.split(',').where((id) => id.isNotEmpty).toSet().intersection(personIds.toSet()).isNotEmpty) {
            return false;
          }
        }
        final id = const Uuid().v4();
        await _db.into(_db.mealPlanEntries).insert(MealPlanEntriesCompanion.insert(
              id: id,
              planId: planId,
              recipeId: recipeId,
              recipeName: recipeName,
              plannedDate: plannedDate,
              mealType: mealType,
              scope: 1,
              people: Value(personNames.join(', ')),
              personIds: Value(personIds.join(',')),
              assignments: Value(jsonEncode([
                for (var i = 0; i < personIds.length; i++)
                  MealPlanAssignment(
                    personId: personIds[i],
                    personName: i < personNames.length ? personNames[i] : '',
                    assignedRecipeId: recipeId,
                    assignedRecipeName: recipeName,
                  ).toJson(),
              ])),
            ));
        await _outbox.enqueue(type: MealPlanCommandType.addEntry, planId: planId, payload: {
          'entryId': id,
          'recipeId': recipeId,
          'plannedDate': plannedDate,
          'mealType': mealType,
          'personIds': personIds,
        });
        return true;
      });

  /// Changes what one person eats at a meal: the recipe, how much, and notes. Changing the recipe drops the old
  /// recipe's variation (it would not belong to the new one).
  Future<void> updateAssignment(
    String planId,
    String entryId,
    String personId, {
    required String assignedRecipeId,
    required String assignedRecipeName,
    required double portionMultiplier,
    String? notes,
  }) =>
      _db.transaction(() async {
        final row = await (_db.select(_db.mealPlanEntries)..where((e) => e.id.equals(entryId))).getSingleOrNull();
        if (row == null) return;
        final all = assignmentsOf(row);
        final index = all.indexWhere((a) => a.personId == personId);
        if (index < 0) return;
        final old = all[index];
        final cleanNotes = notes?.trim().isEmpty ?? true ? null : notes!.trim();
        final updated = MealPlanAssignment(
          personId: personId,
          personName: old.personName,
          assignedRecipeId: assignedRecipeId,
          assignedRecipeName: assignedRecipeName,
          recipeVariationId: assignedRecipeId == old.assignedRecipeId ? old.recipeVariationId : null,
          portionMultiplier: portionMultiplier,
          notes: cleanNotes,
        );
        all[index] = updated;
        await (_db.update(_db.mealPlanEntries)..where((e) => e.id.equals(entryId)))
            .write(MealPlanEntriesCompanion(assignments: Value(jsonEncode([for (final a in all) a.toJson()]))));
        await _outbox.enqueue(type: MealPlanCommandType.updateAssignment, planId: planId, payload: {
          'entryId': entryId,
          'personId': personId,
          'assignedRecipeId': updated.assignedRecipeId,
          'recipeVariationId': updated.recipeVariationId,
          'portionMultiplier': updated.portionMultiplier,
          'notes': updated.notes,
        });
      });

  /// The two meals exchange their slots (date and meal type), as on the server.
  Future<void> swapEntries(String planId, String entryAId, String entryBId) => _db.transaction(() async {
        if (entryAId == entryBId) return;
        final a = await (_db.select(_db.mealPlanEntries)..where((e) => e.id.equals(entryAId))).getSingleOrNull();
        final b = await (_db.select(_db.mealPlanEntries)..where((e) => e.id.equals(entryBId))).getSingleOrNull();
        if (a == null || b == null) return;
        await (_db.update(_db.mealPlanEntries)..where((e) => e.id.equals(a.id)))
            .write(MealPlanEntriesCompanion(plannedDate: Value(b.plannedDate), mealType: Value(b.mealType)));
        await (_db.update(_db.mealPlanEntries)..where((e) => e.id.equals(b.id)))
            .write(MealPlanEntriesCompanion(plannedDate: Value(a.plannedDate), mealType: Value(a.mealType)));
        await _outbox.enqueue(
          type: MealPlanCommandType.swapEntries,
          planId: planId,
          payload: {'entryAId': a.id, 'entryBId': b.id},
        );
      });

  /// Drops the plan and its queued edits (they would only edit something that is going), then queues one delete.
  Future<void> deletePlan(String planId) => _db.transaction(() async {
        await (_db.delete(_db.mealPlanEntries)..where((e) => e.planId.equals(planId))).go();
        await (_db.delete(_db.mealPlans)..where((p) => p.id.equals(planId))).go();
        await _outbox.deleteAllForPlan(planId);
        await _outbox.enqueue(type: MealPlanCommandType.deletePlan, planId: planId, payload: const {});
      });

  /// Dismissing a refused command just clears it; the next pull shows the server's version of the plan.
  Future<void> dismiss(MealPlanCommand command) => _outbox.delete(command.id);

  // ---- sync

  Future<void> applyPull({required List<MealPlanDto> upserts, required Set<String> removeIds}) =>
      _db.transaction(() async {
        for (final id in removeIds) {
          await (_db.delete(_db.mealPlanEntries)..where((e) => e.planId.equals(id))).go();
          await (_db.delete(_db.mealPlans)..where((p) => p.id.equals(id))).go();
        }
        for (final p in upserts) {
          await _db.into(_db.mealPlans).insertOnConflictUpdate(MealPlansCompanion.insert(
                id: p.id,
                name: p.name,
                householdId: Value(p.householdId),
                updatedAt: p.updatedAt,
              ));
          await (_db.delete(_db.mealPlanEntries)..where((e) => e.planId.equals(p.id))).go();
          for (final e in p.entries) {
            await _db.into(_db.mealPlanEntries).insert(MealPlanEntriesCompanion.insert(
                  id: e.id,
                  planId: p.id,
                  recipeId: e.recipeId,
                  recipeName: e.recipeName,
                  saladRecipeName: Value(e.saladRecipeName),
                  plannedDate: e.plannedDate,
                  mealType: e.mealType,
                  scope: e.scope,
                  people: Value(e.people.join(', ')),
                  personIds: Value(e.personIds.join(',')),
                  assignments: Value(jsonEncode([for (final a in e.assignments) a.toJson()])),
                ));
          }
        }
      });
}

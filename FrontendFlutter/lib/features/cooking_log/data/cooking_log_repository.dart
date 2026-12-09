import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/db/app_database.dart';
import '../api/cooking_log_dto.dart';
import '../logic/stats_logic.dart';
import 'cooking_log_outbox.dart';

enum HistoryState { synced, waiting, refused }

class HistoryItem {
  const HistoryItem({required this.entry, required this.state, this.command});

  final CookingLogRow entry;
  final HistoryState state;

  /// The refused command, when [state] is [HistoryState.refused].
  final CookingLogCommand? command;
}

/// How often a recipe was cooked and when last (a `yyyy-MM-dd` date).
class CookingStat {
  const CookingStat({
    required this.recipeId,
    required this.recipeName,
    required this.timesCooked,
    required this.lastCookedOn,
  });

  final String recipeId;
  final String recipeName;
  final int timesCooked;
  final String lastCookedOn;
}

/// Local cooking log. Every edit changes the database and queues its command in one transaction.
class CookingLogRepository {
  CookingLogRepository(this._db, this._outbox, {Uuid? uuid, DateTime Function()? clock})
      : _uuid = uuid ?? const Uuid(),
        _clock = clock ?? (() => DateTime.now().toUtc());

  final AppDatabase _db;
  final CookingLogOutbox _outbox;
  final Uuid _uuid;
  final DateTime Function() _clock;

  static const historyLimit = 20;

  /// The ids of the people recorded as having cooked [entry].
  static List<String> preparers(CookingLogRow entry) => [for (final id in entry.preparedBy.split(',')) if (id.isNotEmpty) id];

  /// `yyyy-MM-dd`, the server's `DateOnly`.
  static String dateOnly(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  // Entries and their queue both feed the history, so both are watched.
  // drift shares a watch stream between queries with identical SQL (and keeps the first one's tables), so each
  // 'something changed' stream needs SQL of its own.
  Stream<void> _changes() =>
      _db.customSelect("SELECT 'cooking_log'", readsFrom: {_db.cookingLogEntries, _db.cookingLogOutboxCommands}).watch();

  Stream<List<HistoryItem>> watchForRecipe(String recipeId) => _changes().asyncMap((_) async {
        final entries = await (_db.select(_db.cookingLogEntries)
              ..where((e) => e.recipeId.equals(recipeId))
              ..orderBy([
                (e) => OrderingTerm(expression: e.cookedOn, mode: OrderingMode.desc),
                (e) => OrderingTerm(expression: e.createdAt, mode: OrderingMode.desc),
              ])
              ..limit(historyLimit))
            .get();
        final commands = await _outbox.all();
        return [
          for (final e in entries)
            () {
              final mine = commands.where((c) => c.entryId == e.id).toList();
              final refused = mine.where((c) => c.status == CookingLogCommandStatus.rejected).firstOrNull;
              return HistoryItem(
                entry: e,
                state: refused != null
                    ? HistoryState.refused
                    : (mine.isNotEmpty ? HistoryState.waiting : HistoryState.synced),
                command: refused,
              );
            }(),
        ];
      });

  /// Per recipe still on the phone: times cooked and the last day, most cooked first, then the latest. Worked out
  /// from the local log, so it works offline and matches the server's report.
  Stream<List<CookingStat>> watchStats() =>
      _db.customSelect("SELECT 'cooking_stats'", readsFrom: {_db.cookingLogEntries, _db.recipes}).watch().asyncMap((_) async {
        final names = {for (final r in await _db.select(_db.recipes).get()) r.id: r.name};
        final byRecipe = <String, List<String>>{};
        for (final e in await _db.select(_db.cookingLogEntries).get()) {
          if (names.containsKey(e.recipeId)) (byRecipe[e.recipeId] ??= []).add(e.cookedOn);
        }
        final stats = [
          for (final g in byRecipe.entries)
            CookingStat(
              recipeId: g.key,
              recipeName: names[g.key]!,
              timesCooked: g.value.length,
              lastCookedOn: g.value.reduce((a, b) => a.compareTo(b) >= 0 ? a : b),
            ),
        ]..sort((a, b) {
            final byCount = b.timesCooked.compareTo(a.timesCooked);
            return byCount != 0 ? byCount : b.lastCookedOn.compareTo(a.lastCookedOn);
          });
        return stats;
      });

  /// Every entry with what the phone knows about its recipe, for the statistics tabs. Entries whose recipe is no
  /// longer on the phone stay (under the name they were logged with) but have no type, cuisine or rating.
  Stream<List<StatEntry>> watchEntries() =>
      _db.customSelect("SELECT 'cooking_entries'", readsFrom: {_db.cookingLogEntries, _db.recipes}).watch().asyncMap((_) async {
        final recipes = {for (final r in await _db.select(_db.recipes).get()) r.id: r};
        return [
          for (final e in await _db.select(_db.cookingLogEntries).get())
            StatEntry(
              id: e.id,
              recipeId: e.recipeId,
              name: recipes[e.recipeId]?.name ?? e.recipeName,
              date: DateTime.parse(e.cookedOn),
              servings: e.servings,
              cooks: preparers(e),
              type: recipes[e.recipeId]?.recipeType,
              origin: recipes[e.recipeId]?.origin,
              stars: recipes[e.recipeId]?.myRatingStars?.toDouble() ?? recipes[e.recipeId]?.averageStars,
            ),
        ];
      });

  Future<Set<String>> allIds() async => {for (final e in await _db.select(_db.cookingLogEntries).get()) e.id};

  // ---- edits (offline)

  /// "I cooked this". [cookedOn] is a date; the server wants it no later than tomorrow in UTC.
  Future<String> log({
    required String recipeId,
    required String recipeName,
    required DateTime cookedOn,
    required int servings,
    String? notes,
    List<String> preparedBy = const [],
  }) =>
      _db.transaction(() async {
        final id = _uuid.v4();
        final date = dateOnly(cookedOn);
        final cleanNotes = (notes == null || notes.trim().isEmpty) ? null : notes.trim();
        await _db.into(_db.cookingLogEntries).insert(CookingLogEntriesCompanion.insert(
              id: id,
              recipeId: recipeId,
              recipeName: recipeName,
              cookedOn: date,
              servings: servings,
              notes: Value(cleanNotes),
              preparedBy: Value(preparedBy.join(',')),
              createdAt: _clock(),
            ));
        await _outbox.enqueue(
          type: CookingLogCommandType.logEntry,
          entryId: id,
          payload: {
            'recipeId': recipeId,
            'cookedOn': date,
            'servings': servings,
            'notes': cleanNotes,
            'preparedByPersonIds': preparedBy.isEmpty ? null : preparedBy,
          },
        );
        return id;
      });

  Future<void> deleteEntry(String entryId) => _db.transaction(() async {
        final loggedOffline = await _outbox.entryIdsLoggedOffline();
        await (_db.delete(_db.cookingLogEntries)..where((e) => e.id.equals(entryId))).go();
        if (loggedOffline.contains(entryId)) {
          // The server never heard of it: forget it instead of sending a log then a delete.
          await _outbox.deleteAllForEntry(entryId);
        } else {
          await _outbox.enqueue(type: CookingLogCommandType.deleteEntry, entryId: entryId, payload: const {});
        }
      });

  /// Dismissing a refused command. A refused log takes the local entry with it; a refused delete just goes (the
  /// entry is still on the server and stays).
  Future<void> dismiss(CookingLogCommand command) => _db.transaction(() async {
        if (command.type == CookingLogCommandType.logEntry) {
          await (_db.delete(_db.cookingLogEntries)..where((e) => e.id.equals(command.entryId))).go();
          await _outbox.deleteAllForEntry(command.entryId);
        } else {
          await _outbox.delete(command.id);
        }
      });

  // ---- sync

  Future<void> applyPull({required List<CookingLogEntryDto> upserts, required Set<String> removeIds}) =>
      _db.transaction(() async {
        for (final id in removeIds) {
          await (_db.delete(_db.cookingLogEntries)..where((e) => e.id.equals(id))).go();
        }
        for (final e in upserts) {
          await _db.into(_db.cookingLogEntries).insertOnConflictUpdate(CookingLogEntriesCompanion.insert(
                id: e.id,
                recipeId: e.recipeId,
                recipeName: e.recipeName,
                cookedOn: e.cookedOn,
                servings: e.servings,
                notes: Value(e.notes),
                preparedBy: Value(e.preparedByPersonIds.join(',')),
                createdAt: e.createdAt,
              ));
        }
      });
}

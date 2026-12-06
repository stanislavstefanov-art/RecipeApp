import 'sync_ports.dart';

/// "Ride an existing wake": the free Azure SQL database is billed per wake window, so automatic runs happen only
/// when the pull interval has passed, when queued edits have waited too long, or while the database is probably
/// still awake from the last contact. The user's own refresh always runs.
class SyncSchedule {
  const SyncSchedule({required this.interval});

  static const firstBackoff = Duration(minutes: 15);
  static const secondBackoff = Duration(hours: 1);

  /// Queued edits never wait longer than this for an automatic run.
  static const staleOutboxAfter = Duration(hours: 6);

  /// A push after an edit is "free" only if the server answered this recently (the database is likely awake).
  static const awakeWindow = Duration(minutes: 45);

  final Duration interval;

  bool isDue(SyncMeta meta, DateTime now, {required bool manual, DateTime? oldestPendingAt}) {
    if (manual) return true;
    final next = meta.nextAttemptAt;
    if (next != null) return !now.isBefore(next);
    final last = meta.lastSuccessAt;
    if (last == null || now.difference(last) >= interval) return true;
    return oldestPendingAt != null && now.difference(oldestPendingAt) >= staleOutboxAfter;
  }

  /// The debounced run after an edit: only if it rides a wake that is probably still on.
  bool isDueAfterEdit(SyncMeta meta, DateTime now) {
    final contact = meta.lastServerContactAt;
    if (contact == null || now.difference(contact) > awakeWindow) return false;
    final next = meta.nextAttemptAt;
    return next == null || !now.isBefore(next);
  }

  Duration backoffFor(int failureCount) => switch (failureCount) {
        <= 1 => firstBackoff,
        2 => secondBackoff,
        _ => interval,
      };
}

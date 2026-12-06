import 'sync_ports.dart';

/// "Ride an existing wake": automatic runs only when the pull interval has passed (or a back-off elapsed);
/// the user's own refresh always runs.
class SyncSchedule {
  const SyncSchedule({required this.interval});

  static const firstBackoff = Duration(minutes: 15);
  static const secondBackoff = Duration(hours: 1);

  final Duration interval;

  bool isDue(SyncMeta meta, DateTime now, {required bool manual}) {
    if (manual) return true;
    final next = meta.nextAttemptAt;
    if (next != null) return !now.isBefore(next);
    final last = meta.lastSuccessAt;
    return last == null || now.difference(last) >= interval;
  }

  Duration backoffFor(int failureCount) => switch (failureCount) {
        <= 1 => firstBackoff,
        2 => secondBackoff,
        _ => interval,
      };
}

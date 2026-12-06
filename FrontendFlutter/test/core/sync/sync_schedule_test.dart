import 'package:flutter_test/flutter_test.dart';
import 'package:recipes_flutter/core/sync/sync_ports.dart';
import 'package:recipes_flutter/core/sync/sync_schedule.dart';

void main() {
  final now = DateTime.utc(2026, 12, 6, 12);
  const schedule = SyncSchedule(interval: Duration(hours: 6));

  test('never synced is due', () => expect(schedule.isDue(const SyncMeta(), now, manual: false), isTrue));

  test('inside the interval is not due', () {
    final meta = SyncMeta(lastSuccessAt: now.subtract(const Duration(hours: 2)));
    expect(schedule.isDue(meta, now, manual: false), isFalse);
  });

  test('after the interval is due', () {
    final meta = SyncMeta(lastSuccessAt: now.subtract(const Duration(hours: 6)));
    expect(schedule.isDue(meta, now, manual: false), isTrue);
  });

  test('manual always runs, even during back-off', () {
    final meta = SyncMeta(failureCount: 2, nextAttemptAt: now.add(const Duration(hours: 1)));
    expect(schedule.isDue(meta, now, manual: true), isTrue);
  });

  test('back-off blocks automatic runs until it elapses, then retries', () {
    final meta = SyncMeta(
      lastSuccessAt: now.subtract(const Duration(minutes: 30)),
      failureCount: 1,
      nextAttemptAt: now.add(const Duration(minutes: 5)),
    );
    expect(schedule.isDue(meta, now, manual: false), isFalse);
    expect(schedule.isDue(meta, now.add(const Duration(minutes: 6)), manual: false), isTrue);
  });

  test('queued edits older than 6 h make a run due even inside the interval', () {
    final meta = SyncMeta(lastSuccessAt: now.subtract(const Duration(hours: 1)));

    expect(schedule.isDue(meta, now, manual: false, oldestPendingAt: now.subtract(const Duration(hours: 7))), isTrue);
    expect(schedule.isDue(meta, now, manual: false, oldestPendingAt: now.subtract(const Duration(hours: 5))), isFalse);
  });

  test('stale queued edits do not override a back-off', () {
    final meta = SyncMeta(
      lastSuccessAt: now.subtract(const Duration(hours: 1)),
      failureCount: 1,
      nextAttemptAt: now.add(const Duration(minutes: 5)),
    );

    expect(schedule.isDue(meta, now, manual: false, oldestPendingAt: now.subtract(const Duration(hours: 9))), isFalse);
  });

  test('after an edit, push only while the server was reached within the last 45 minutes', () {
    expect(schedule.isDueAfterEdit(SyncMeta(lastServerContactAt: now.subtract(const Duration(minutes: 10))), now), isTrue);
    expect(schedule.isDueAfterEdit(SyncMeta(lastServerContactAt: now.subtract(const Duration(minutes: 45))), now), isTrue);
    expect(schedule.isDueAfterEdit(SyncMeta(lastServerContactAt: now.subtract(const Duration(minutes: 46))), now), isFalse);
    expect(schedule.isDueAfterEdit(const SyncMeta(), now), isFalse);
  });

  test('after an edit, a back-off still holds', () {
    final meta = SyncMeta(
      lastServerContactAt: now.subtract(const Duration(minutes: 5)),
      nextAttemptAt: now.add(const Duration(minutes: 10)),
    );

    expect(schedule.isDueAfterEdit(meta, now), isFalse);
  });

  test('back-off grows 15 min, 1 h, then the interval', () {
    expect(schedule.backoffFor(1), const Duration(minutes: 15));
    expect(schedule.backoffFor(2), const Duration(hours: 1));
    expect(schedule.backoffFor(3), const Duration(hours: 6));
  });
}

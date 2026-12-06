import 'dart:math';

import '../api/api_exceptions.dart';
import 'sync_ports.dart';
import 'sync_schedule.dart';

enum SyncRunStatus { synced, notDue, busy, failed, signInNeeded }

class SyncRunResult {
  const SyncRunResult(this.status, {this.changed = 0});

  final SyncRunStatus status;

  /// Records upserted or removed locally in this run.
  final int changed;
}

/// Pull-only sync (FL-1). Pure Dart over ports so it is tested without Flutter.
/// The watermark is the server's `serverTime`, written only after the resource committed the pull.
class SyncEngine {
  SyncEngine({
    required this.resources,
    required this.state,
    required this.schedule,
    DateTime Function()? clock,
  }) : _clock = clock ?? (() => DateTime.now().toUtc());

  static const maxIdsPerRequest = 200;

  final List<SyncResource> resources;
  final SyncStateStore state;
  final SyncSchedule schedule;
  final DateTime Function() _clock;
  bool _running = false;

  Future<SyncRunResult> run({bool manual = false}) async {
    if (_running) return const SyncRunResult(SyncRunStatus.busy);
    _running = true;
    try {
      final meta = await state.readMeta();
      final startedAt = _clock();
      if (!schedule.isDue(meta, startedAt, manual: manual)) {
        return const SyncRunResult(SyncRunStatus.notDue);
      }
      return await _runDue(meta, startedAt);
    } finally {
      _running = false;
    }
  }

  Future<SyncRunResult> _runDue(SyncMeta meta, DateTime startedAt) async {
    try {
      var changed = 0;
      for (final resource in resources) {
        changed += await _pull(resource);
      }
      final finishedAt = _clock();
      await state.writeMeta(SyncMeta(
        lastAttemptAt: startedAt,
        lastSuccessAt: finishedAt,
        lastServerContactAt: finishedAt,
        lastOutcome: SyncOutcome.synced,
      ));
      return SyncRunResult(SyncRunStatus.synced, changed: changed);
    } on UnauthorizedException {
      await state.writeMeta(SyncMeta(
        lastAttemptAt: startedAt,
        lastSuccessAt: meta.lastSuccessAt,
        lastServerContactAt: _clock(),
        failureCount: meta.failureCount,
        lastOutcome: SyncOutcome.signInNeeded,
      ));
      return const SyncRunResult(SyncRunStatus.signInNeeded);
    } on ServerUnavailableException catch (e) {
      // The free database is waking: wait as told, quietly. Without Retry-After it is a normal failure.
      final failures = e.retryAfter == null ? meta.failureCount + 1 : meta.failureCount;
      await _recordFailure(meta, startedAt, failures, e.retryAfter ?? schedule.backoffFor(failures));
      return const SyncRunResult(SyncRunStatus.failed);
    } catch (_) {
      final failures = meta.failureCount + 1;
      await _recordFailure(meta, startedAt, failures, schedule.backoffFor(failures));
      return const SyncRunResult(SyncRunStatus.failed);
    }
  }

  Future<void> _recordFailure(SyncMeta meta, DateTime startedAt, int failures, Duration wait) =>
      state.writeMeta(SyncMeta(
        lastAttemptAt: startedAt,
        lastSuccessAt: meta.lastSuccessAt,
        lastServerContactAt: meta.lastServerContactAt,
        nextAttemptAt: startedAt.add(wait),
        failureCount: failures,
        lastOutcome: SyncOutcome.failed,
      ));

  Future<int> _pull(SyncResource resource) async {
    final watermark = await state.readWatermark(resource.kind);
    final first = await resource.fetchChanges(watermark);
    final local = await resource.localIds();
    final live = first.liveIds.toSet();

    final missing = live.difference(local).difference(first.itemIds.toSet()).toList();
    final batches = [first];
    for (var i = 0; i < missing.length; i += maxIdsPerRequest) {
      batches.add(await resource.fetchByIds(missing.sublist(i, min(i + maxIdsPerRequest, missing.length))));
    }

    final remove = local.difference(live);
    await resource.commit(batches: batches, removeIds: remove);
    await state.writeWatermark(resource.kind, first.serverTime);
    return batches.fold<int>(0, (n, b) => n + b.itemIds.length) + remove.length;
  }
}

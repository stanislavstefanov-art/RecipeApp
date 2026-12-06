import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:recipes_flutter/core/api/api_exceptions.dart';
import 'package:recipes_flutter/core/sync/outbox/outbox_pusher.dart';
import 'package:recipes_flutter/core/sync/sync_engine.dart';
import 'package:recipes_flutter/core/sync/sync_ports.dart';
import 'package:recipes_flutter/core/sync/sync_schedule.dart';

class FakeResource implements SyncResource {
  Set<String> local = {};
  final List<DateTime?> sinceCalls = [];
  final List<List<String>> idCalls = [];
  PullBatch Function(DateTime? since)? onChanges;
  Object? error;
  Completer<void>? gate;
  List<PullBatch>? committedBatches;
  Set<String>? committedRemovals;

  @override
  String get kind => 'recipes';

  @override
  Future<PullBatch> fetchChanges(DateTime? changedSince) async {
    sinceCalls.add(changedSince);
    if (gate != null) await gate!.future;
    if (error != null) throw error!;
    return onChanges!(changedSince);
  }

  @override
  Future<PullBatch> fetchByIds(List<String> ids) async {
    idCalls.add(ids);
    return PullBatch(serverTime: DateTime.utc(2000), itemIds: ids, liveIds: const [], payload: ids);
  }

  @override
  Future<Set<String>> localIds() async => local;

  @override
  Future<void> commit({required List<PullBatch> batches, required Set<String> removeIds}) async {
    committedBatches = batches;
    committedRemovals = removeIds;
  }
}

class MemoryStateStore implements SyncStateStore {
  SyncMeta meta = const SyncMeta();
  final Map<String, DateTime> watermarks = {};

  @override
  Future<SyncMeta> readMeta() async => meta;

  @override
  Future<void> writeMeta(SyncMeta value) async => meta = value;

  @override
  Future<DateTime?> readWatermark(String kind) async => watermarks[kind];

  @override
  Future<void> writeWatermark(String kind, DateTime value) async => watermarks[kind] = value;
}

void main() {
  final now = DateTime.utc(2026, 12, 6, 12);
  final serverTime = DateTime.utc(2026, 12, 6, 11, 59);
  late FakeResource resource;
  late MemoryStateStore state;
  late SyncEngine engine;

  PullBatch batch({List<String> items = const [], List<String> live = const []}) =>
      PullBatch(serverTime: serverTime, itemIds: items, liveIds: live, payload: items);

  setUp(() {
    resource = FakeResource();
    state = MemoryStateStore();
    engine = SyncEngine(
      resources: [resource],
      state: state,
      schedule: const SyncSchedule(interval: Duration(hours: 6)),
      clock: () => now,
    );
  });

  test('first sync pulls everything and stores the server watermark', () async {
    resource.onChanges = (_) => batch(items: ['a', 'b'], live: ['a', 'b']);

    final result = await engine.run();

    expect(result.status, SyncRunStatus.synced);
    expect(resource.sinceCalls, [null]);
    expect(state.watermarks['recipes'], serverTime);
    expect(state.meta.lastSuccessAt, now);
    expect(state.meta.lastOutcome, SyncOutcome.synced);
  });

  test('incremental sync sends the watermark', () async {
    state.watermarks['recipes'] = DateTime.utc(2026, 12, 1);
    resource.onChanges = (_) => batch();

    await engine.run(manual: true);

    expect(resource.sinceCalls, [DateTime.utc(2026, 12, 1)]);
  });

  test('local recipes missing from liveIds are removed', () async {
    resource.local = {'a', 'gone'};
    resource.onChanges = (_) => batch(live: ['a']);

    await engine.run();

    expect(resource.committedRemovals, {'gone'});
  });

  test('live ids unknown locally are fetched by id in chunks of 200', () async {
    final live = [for (var i = 0; i < 250; i++) 'id$i'];
    resource.onChanges = (_) => batch(items: ['id0'], live: live);

    await engine.run();

    expect(resource.idCalls, hasLength(2));
    expect(resource.idCalls[0], hasLength(200));
    expect(resource.idCalls[1], hasLength(49));
    expect(resource.idCalls.expand((c) => c), isNot(contains('id0')));
    expect(resource.committedBatches, hasLength(3));
  });

  test('not due inside the interval makes no request', () async {
    state.meta = SyncMeta(lastSuccessAt: now.subtract(const Duration(hours: 1)));

    final result = await engine.run();

    expect(result.status, SyncRunStatus.notDue);
    expect(resource.sinceCalls, isEmpty);
  });

  test('401 reports sign-in needed and keeps watermark and data', () async {
    state.watermarks['recipes'] = DateTime.utc(2026, 12, 1);
    resource.error = const UnauthorizedException();

    final result = await engine.run();

    expect(result.status, SyncRunStatus.signInNeeded);
    expect(state.watermarks['recipes'], DateTime.utc(2026, 12, 1));
    expect(resource.committedBatches, isNull);
    expect(state.meta.lastOutcome, SyncOutcome.signInNeeded);
  });

  test('network failure backs off 15 minutes without moving the watermark', () async {
    resource.error = const NetworkException();

    final result = await engine.run();

    expect(result.status, SyncRunStatus.failed);
    expect(state.meta.failureCount, 1);
    expect(state.meta.nextAttemptAt, now.add(const Duration(minutes: 15)));
    expect(state.watermarks, isEmpty);
  });

  test('503 with Retry-After waits that long and does not count as a failure', () async {
    resource.error = const ServerUnavailableException(retryAfter: Duration(seconds: 40));

    await engine.run();

    expect(state.meta.failureCount, 0);
    expect(state.meta.nextAttemptAt, now.add(const Duration(seconds: 40)));
  });

  test('unexpected payload errors are reported as a failed run, not thrown', () async {
    resource.error = TypeError();

    final result = await engine.run();

    expect(result.status, SyncRunStatus.failed);
  });

  test('success clears failure state', () async {
    state.meta = SyncMeta(failureCount: 2, nextAttemptAt: now.subtract(const Duration(minutes: 1)));
    resource.onChanges = (_) => batch();

    await engine.run();

    expect(state.meta.failureCount, 0);
    expect(state.meta.nextAttemptAt, isNull);
  });

  test('a second run while one is going returns busy', () async {
    resource.gate = Completer<void>();
    resource.onChanges = (_) => batch();

    final first = engine.run(manual: true);
    await Future<void>.delayed(Duration.zero);
    final second = await engine.run(manual: true);
    resource.gate!.complete();

    expect(second.status, SyncRunStatus.busy);
    expect((await first).status, SyncRunStatus.synced);
  });

  group('with queued edits', () {
    final order = <String>[];

    SyncEngine engineWith(Future<PushResult> Function() push, {DateTime? oldestPending}) => SyncEngine(
          resources: [resource],
          state: state,
          schedule: const SyncSchedule(interval: Duration(hours: 6)),
          clock: () => now,
          push: push,
          oldestPendingAt: () async => oldestPending,
        );

    setUp(order.clear);

    test('pushes first, then pulls', () async {
      resource.onChanges = (_) {
        order.add('pull');
        return batch();
      };
      final e = engineWith(() async {
        order.add('push');
        return const PushResult(sent: 2);
      });

      final result = await e.run();

      expect(order, ['push', 'pull']);
      expect(result.status, SyncRunStatus.synced);
      expect(result.pushed, 2);
    });

    test('recipes whose queue drained are re-fetched by id even if the pull did not return them', () async {
      resource.local = {'r1'};
      resource.onChanges = (_) => batch(live: ['r1']);
      final e = engineWith(() async => const PushResult(sent: 1, drainedRecipeIds: {'r1'}));

      await e.run();

      expect(resource.idCalls, [
        ['r1'],
      ]);
    });

    test('a push that hits 401 stops the run before pulling', () async {
      resource.onChanges = (_) {
        order.add('pull');
        return batch();
      };
      final e = engineWith(() async => throw const UnauthorizedException());

      final result = await e.run();

      expect(result.status, SyncRunStatus.signInNeeded);
      expect(order, isEmpty);
    });

    test('a push that hits the network error backs off like a failed pull', () async {
      final e = engineWith(() async => throw const NetworkException());

      final result = await e.run();

      expect(result.status, SyncRunStatus.failed);
      expect(state.meta.nextAttemptAt, now.add(const Duration(minutes: 15)));
    });

    test('queued edits older than 6 h trigger a run even inside the pull interval', () async {
      state.meta = SyncMeta(lastSuccessAt: now.subtract(const Duration(hours: 1)));
      resource.onChanges = (_) => batch();
      final e = engineWith(() async => const PushResult(sent: 1),
          oldestPending: now.subtract(const Duration(hours: 7)));

      expect((await e.run()).status, SyncRunStatus.synced);
    });

    test('afterEdit runs only when the server was reached within 45 minutes', () async {
      state.meta = SyncMeta(
        lastSuccessAt: now.subtract(const Duration(hours: 1)),
        lastServerContactAt: now.subtract(const Duration(minutes: 20)),
      );
      resource.onChanges = (_) => batch();
      final e = engineWith(() async => const PushResult(sent: 1));

      expect((await e.run(afterEdit: true)).status, SyncRunStatus.synced);

      state.meta = SyncMeta(
        lastSuccessAt: now.subtract(const Duration(hours: 1)),
        lastServerContactAt: now.subtract(const Duration(hours: 2)),
      );
      expect((await e.run(afterEdit: true)).status, SyncRunStatus.notDue);
    });
  });
}
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipes_flutter/core/db/app_database.dart';
import 'package:recipes_flutter/core/sync/drift_sync_state_store.dart';
import 'package:recipes_flutter/core/sync/sync_ports.dart';

void main() {
  late AppDatabase db;
  late DriftSyncStateStore store;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    store = DriftSyncStateStore(db);
  });
  tearDown(() => db.close());

  test('empty store returns defaults', () async {
    expect((await store.readMeta()).failureCount, 0);
    expect(await store.readWatermark('recipes'), isNull);
  });

  test('meta and watermark round-trip with microsecond precision', () async {
    final mark = DateTime.utc(2026, 12, 6, 11, 59, 1, 123, 456);
    await store.writeWatermark('recipes', mark);
    await store.writeMeta(SyncMeta(lastSuccessAt: mark, failureCount: 2, lastOutcome: SyncOutcome.failed));

    expect(await store.readWatermark('recipes'), mark);
    final meta = await store.readMeta();
    expect(meta.lastSuccessAt, mark);
    expect(meta.failureCount, 2);
    expect(meta.lastOutcome, SyncOutcome.failed);
  });
}

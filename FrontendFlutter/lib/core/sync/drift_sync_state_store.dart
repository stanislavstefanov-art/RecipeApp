import 'dart:convert';

import 'package:drift/drift.dart';

import '../db/app_database.dart';
import 'sync_ports.dart';

/// Watermarks are stored as ISO strings (microsecond precision; drift's DateTime column keeps only seconds).
class DriftSyncStateStore implements SyncStateStore {
  DriftSyncStateStore(this._db);

  static const _metaKey = 'meta';
  final AppDatabase _db;

  @override
  Future<SyncMeta> readMeta() async {
    final raw = await _read(_metaKey);
    return raw == null ? const SyncMeta() : SyncMeta.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  @override
  Future<void> writeMeta(SyncMeta meta) => _write(_metaKey, jsonEncode(meta.toJson()));

  @override
  Future<DateTime?> readWatermark(String kind) async {
    final raw = await _read('watermark.$kind');
    return raw == null ? null : DateTime.parse(raw).toUtc();
  }

  @override
  Future<void> writeWatermark(String kind, DateTime value) =>
      _write('watermark.$kind', value.toUtc().toIso8601String());

  Future<String?> _read(String key) async =>
      (await (_db.select(_db.syncStates)..where((s) => s.key.equals(key))).getSingleOrNull())?.value;

  Future<void> _write(String key, String value) =>
      _db.into(_db.syncStates).insertOnConflictUpdate(SyncStatesCompanion.insert(key: key, value: Value(value)));
}

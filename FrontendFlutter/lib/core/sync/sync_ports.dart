/// One pulled page as the engine sees it. [payload] is opaque: only the owning [SyncResource] reads it.
class PullBatch {
  const PullBatch({required this.serverTime, required this.itemIds, required this.liveIds, required this.payload});

  final DateTime serverTime;
  final List<String> itemIds;
  final List<String> liveIds;
  final Object payload;
}

/// One record kind (recipes now; shopping lists, meal plans… in later phases): how to fetch it from the
/// server and how to apply it to the local database.
abstract interface class SyncResource {
  String get kind;
  Future<PullBatch> fetchChanges(DateTime? changedSince);
  Future<PullBatch> fetchByIds(List<String> ids);
  Future<Set<String>> localIds();

  /// Applies every batch and removes [removeIds] atomically.
  Future<void> commit({required List<PullBatch> batches, required Set<String> removeIds});
}

enum SyncOutcome { synced, failed, signInNeeded }

/// Run bookkeeping. All times UTC.
class SyncMeta {
  const SyncMeta({
    this.lastAttemptAt,
    this.lastSuccessAt,
    this.lastServerContactAt,
    this.nextAttemptAt,
    this.failureCount = 0,
    this.lastOutcome,
  });

  factory SyncMeta.fromJson(Map<String, dynamic> j) => SyncMeta(
        lastAttemptAt: _date(j['lastAttemptAt']),
        lastSuccessAt: _date(j['lastSuccessAt']),
        lastServerContactAt: _date(j['lastServerContactAt']),
        nextAttemptAt: _date(j['nextAttemptAt']),
        failureCount: j['failureCount'] as int? ?? 0,
        lastOutcome: SyncOutcome.values.asNameMap()[j['lastOutcome']],
      );

  final DateTime? lastAttemptAt;
  final DateTime? lastSuccessAt;

  /// Last time the server answered at all. FL-2 pushes only "ride" a wake when this is recent.
  final DateTime? lastServerContactAt;

  /// Automatic runs wait until this time (back-off or Retry-After).
  final DateTime? nextAttemptAt;
  final int failureCount;
  final SyncOutcome? lastOutcome;

  Map<String, dynamic> toJson() => {
        'lastAttemptAt': lastAttemptAt?.toIso8601String(),
        'lastSuccessAt': lastSuccessAt?.toIso8601String(),
        'lastServerContactAt': lastServerContactAt?.toIso8601String(),
        'nextAttemptAt': nextAttemptAt?.toIso8601String(),
        'failureCount': failureCount,
        'lastOutcome': lastOutcome?.name,
      };

  static DateTime? _date(Object? v) => v == null ? null : DateTime.parse(v as String).toUtc();
}

abstract interface class SyncStateStore {
  Future<SyncMeta> readMeta();
  Future<void> writeMeta(SyncMeta meta);
  Future<DateTime?> readWatermark(String kind);
  Future<void> writeWatermark(String kind, DateTime value);
}

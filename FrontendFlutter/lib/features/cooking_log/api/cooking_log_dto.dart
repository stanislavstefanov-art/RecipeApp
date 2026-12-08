/// Wire shapes of `GET /api/cooking-log/sync`.
class CookingLogEntryDto {
  const CookingLogEntryDto({
    required this.id,
    required this.recipeId,
    required this.recipeName,
    required this.cookedOn,
    required this.servings,
    required this.createdAt,
    this.notes,
    this.preparedByPersonIds = const [],
  });

  factory CookingLogEntryDto.fromJson(Map<String, dynamic> j) => CookingLogEntryDto(
        id: j['id'] as String,
        recipeId: j['recipeId'] as String,
        recipeName: j['recipeName'] as String? ?? '',
        cookedOn: j['cookedOn'] as String,
        servings: j['servings'] as int,
        notes: j['notes'] as String?,
        createdAt: DateTime.parse(j['createdAt'] as String).toUtc(),
        preparedByPersonIds: [for (final p in (j['preparedByPersonIds'] as List?) ?? const []) p as String],
      );

  final String id;
  final String recipeId;
  final String recipeName;
  final String cookedOn;
  final int servings;
  final String? notes;
  final DateTime createdAt;

  /// People recorded as having cooked it.
  final List<String> preparedByPersonIds;
}

class CookingLogSyncPage {
  const CookingLogSyncPage({required this.serverTime, required this.items, required this.liveIds});

  factory CookingLogSyncPage.fromJson(Map<String, dynamic> j) => CookingLogSyncPage(
        serverTime: DateTime.parse(j['serverTime'] as String).toUtc(),
        items: [for (final i in j['items'] as List) CookingLogEntryDto.fromJson(i as Map<String, dynamic>)],
        liveIds: [for (final id in j['liveIds'] as List) id as String],
      );

  final DateTime serverTime;
  final List<CookingLogEntryDto> items;
  final List<String> liveIds;
}

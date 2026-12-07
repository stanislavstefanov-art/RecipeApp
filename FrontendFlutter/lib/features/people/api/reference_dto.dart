/// Wire shape of `GET /api/reference-data`.
class ReferenceHouseholdDto {
  const ReferenceHouseholdDto({required this.id, required this.name, required this.personIds});

  factory ReferenceHouseholdDto.fromJson(Map<String, dynamic> j) => ReferenceHouseholdDto(
        id: j['id'] as String,
        name: j['name'] as String,
        personIds: [for (final p in j['personIds'] as List? ?? const []) p as String],
      );

  final String id;
  final String name;
  final List<String> personIds;
}

class ReferencePersonDto {
  const ReferencePersonDto({
    required this.id,
    required this.name,
    required this.dietaryPreferences,
    required this.healthConcerns,
    this.notes,
    this.dateOfBirth,
    this.gender,
  });

  factory ReferencePersonDto.fromJson(Map<String, dynamic> j) => ReferencePersonDto(
        id: j['id'] as String,
        name: j['name'] as String,
        dietaryPreferences: [for (final d in j['dietaryPreferences'] as List? ?? const []) d as int],
        healthConcerns: [for (final c in j['healthConcerns'] as List? ?? const []) c as int],
        notes: j['notes'] as String?,
        dateOfBirth: j['dateOfBirth'] as String?,
        gender: j['gender'] as int?,
      );

  final String id;
  final String name;
  final List<int> dietaryPreferences;
  final List<int> healthConcerns;
  final String? notes;
  final String? dateOfBirth;
  final int? gender;
}

class ReferenceProductDto {
  const ReferenceProductDto({required this.id, required this.name});

  factory ReferenceProductDto.fromJson(Map<String, dynamic> j) =>
      ReferenceProductDto(id: j['id'] as String, name: j['name'] as String);

  final String id;
  final String name;
}

class ReferenceData {
  const ReferenceData({
    required this.serverTime,
    required this.households,
    required this.persons,
    required this.products,
  });

  factory ReferenceData.fromJson(Map<String, dynamic> j) => ReferenceData(
        serverTime: DateTime.parse(j['serverTime'] as String).toUtc(),
        households: [
          for (final h in j['households'] as List? ?? const []) ReferenceHouseholdDto.fromJson(h as Map<String, dynamic>),
        ],
        persons: [
          for (final p in j['persons'] as List? ?? const []) ReferencePersonDto.fromJson(p as Map<String, dynamic>),
        ],
        products: [
          for (final p in j['products'] as List? ?? const []) ReferenceProductDto.fromJson(p as Map<String, dynamic>),
        ],
      );

  final DateTime serverTime;
  final List<ReferenceHouseholdDto> households;
  final List<ReferencePersonDto> persons;
  final List<ReferenceProductDto> products;

  /// Every id in the snapshot; the sync engine uses them as "what is live".
  List<String> get allIds => [
        for (final h in households) h.id,
        for (final p in persons) p.id,
        for (final p in products) p.id,
      ];
}

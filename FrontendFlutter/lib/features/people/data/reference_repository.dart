import 'package:drift/drift.dart';

import '../../../core/api/api_client.dart';
import '../../../core/db/app_database.dart';
import '../../../core/sync/sync_ports.dart';
import '../api/reference_dto.dart';

class HouseholdWithPeople {
  const HouseholdWithPeople({required this.household, required this.people});

  final HouseholdRow household;
  final List<PersonRow> people;
}

class ReferenceApi {
  ReferenceApi(this._client);

  final ApiClient _client;

  Future<ReferenceData> fetch() async =>
      ReferenceData.fromJson(await _client.getJson('/api/reference-data') as Map<String, dynamic>);
}

/// Households, people and product names, read-only on the phone. Replaced as a whole on every sync.
class ReferenceRepository {
  ReferenceRepository(this._db);

  final AppDatabase _db;

  // drift shares a watch stream between queries with identical SQL (and keeps the first one's tables), so each
  // 'something changed' stream needs SQL of its own.
  Stream<void> _changes() => _db.customSelect("SELECT 'reference'", readsFrom: {
        _db.refHouseholds,
        _db.refPersons,
        _db.refHouseholdPersons,
        _db.refProducts,
      }).watch();

  Stream<List<HouseholdWithPeople>> watchHouseholds() => _changes().asyncMap((_) => households());

  Future<List<HouseholdWithPeople>> households() async {
    final households = await (_db.select(_db.refHouseholds)..orderBy([(h) => OrderingTerm(expression: h.name)])).get();
    final persons = {for (final p in await _db.select(_db.refPersons).get()) p.id: p};
    final links = await _db.select(_db.refHouseholdPersons).get();
    return [
      for (final h in households)
        HouseholdWithPeople(
          household: h,
          people: [
            for (final l in links)
              if (l.householdId == h.id && persons.containsKey(l.personId)) persons[l.personId]!,
          ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase())),
        ),
    ];
  }

  /// The people of one household (empty when the household is not known on the phone yet).
  Future<List<PersonRow>> peopleOf(String? householdId) async {
    if (householdId == null) return const [];
    return [
      for (final h in await households())
        if (h.household.id == householdId) ...h.people,
    ];
  }

  /// Everybody on the phone, by name: who can be recorded as having cooked.
  Future<List<PersonRow>> allPeople() async =>
      (await _db.select(_db.refPersons).get())..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

  /// Person id -> name, kept up to date.
  Stream<Map<String, String>> watchPeopleNames() => _db
      .customSelect("SELECT 'reference_people'", readsFrom: {_db.refPersons})
      .watch()
      .asyncMap((_) async => {for (final p in await allPeople()) p.id: p.name});

  Future<Set<String>> allIds() async => {
        for (final h in await _db.select(_db.refHouseholds).get()) h.id,
        for (final p in await _db.select(_db.refPersons).get()) p.id,
        for (final p in await _db.select(_db.refProducts).get()) p.id,
      };

  /// Replaces the whole copy atomically.
  Future<void> replaceAll(ReferenceData data) => _db.transaction(() async {
        await _db.delete(_db.refHouseholdPersons).go();
        await _db.delete(_db.refHouseholds).go();
        await _db.delete(_db.refPersons).go();
        await _db.delete(_db.refProducts).go();
        for (final h in data.households) {
          await _db.into(_db.refHouseholds).insert(RefHouseholdsCompanion.insert(id: h.id, name: h.name));
          for (final personId in h.personIds) {
            await _db
                .into(_db.refHouseholdPersons)
                .insert(RefHouseholdPersonsCompanion.insert(householdId: h.id, personId: personId));
          }
        }
        for (final p in data.persons) {
          await _db.into(_db.refPersons).insert(RefPersonsCompanion.insert(
                id: p.id,
                name: p.name,
                dietaryPreferences: Value(p.dietaryPreferences.join(',')),
                healthConcerns: Value(p.healthConcerns.join(',')),
                notes: Value(p.notes),
                dateOfBirth: Value(p.dateOfBirth),
                gender: Value(p.gender),
              ));
        }
        for (final p in data.products) {
          await _db.into(_db.refProducts).insert(RefProductsCompanion.insert(id: p.id, name: p.name));
        }
      });
}

/// Pulls the snapshot. There is no watermark: every pull is the full (small) picture and replaces the copy.
class ReferenceSyncResource implements SyncResource {
  ReferenceSyncResource(this._api, this._repository);

  final ReferenceApi _api;
  final ReferenceRepository _repository;

  @override
  String get kind => 'referenceData';

  @override
  Future<PullBatch> fetchChanges(DateTime? changedSince) => _fetch();

  @override
  Future<PullBatch> fetchByIds(List<String> ids) => _fetch();

  Future<PullBatch> _fetch() async {
    final data = await _api.fetch();
    return PullBatch(serverTime: data.serverTime, itemIds: data.allIds, liveIds: data.allIds, payload: data);
  }

  @override
  Future<Set<String>> localIds() => _repository.allIds();

  @override
  Future<void> commit({required List<PullBatch> batches, required Set<String> removeIds}) =>
      _repository.replaceAll(batches.first.payload as ReferenceData);
}

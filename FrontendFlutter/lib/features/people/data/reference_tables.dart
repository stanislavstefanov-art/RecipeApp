import 'package:drift/drift.dart';

/// The phone's copy of the signed-in user's households, the people in them and the product names. It is replaced as a
/// whole on every sync (the server sends one small snapshot), so there is no change tracking here.
@DataClassName('HouseholdRow')
class RefHouseholds extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('PersonRow')
class RefPersons extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();

  /// Comma-separated enum ints (DietaryPreference / HealthConcern), e.g. "1,4".
  TextColumn get dietaryPreferences => text().withDefault(const Constant(''))();
  TextColumn get healthConcerns => text().withDefault(const Constant(''))();
  TextColumn get notes => text().nullable()();

  /// `yyyy-MM-dd`.
  TextColumn get dateOfBirth => text().nullable()();
  IntColumn get gender => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('HouseholdPersonRow')
class RefHouseholdPersons extends Table {
  TextColumn get householdId => text()();
  TextColumn get personId => text()();

  @override
  Set<Column> get primaryKey => {householdId, personId};
}

@DataClassName('ProductRow')
class RefProducts extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();

  @override
  Set<Column> get primaryKey => {id};
}

import 'package:drift/drift.dart';

/// Key/value store for sync bookkeeping (watermarks and run metadata), kept in the user's database.
@DataClassName('SyncStateRow')
class SyncStates extends Table {
  TextColumn get key => text()();
  TextColumn get value => text().nullable()();

  @override
  Set<Column> get primaryKey => {key};
}

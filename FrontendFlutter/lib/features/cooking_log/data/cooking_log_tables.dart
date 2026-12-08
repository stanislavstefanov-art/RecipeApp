import 'package:drift/drift.dart';

/// One "I cooked this". The id is chosen on the phone and is the server's id too, so a retried request never makes a
/// second entry. [cookedOn] is a plain date (`yyyy-MM-dd`), like the server's `DateOnly`.
@DataClassName('CookingLogRow')
class CookingLogEntries extends Table {
  TextColumn get id => text()();
  TextColumn get recipeId => text()();
  TextColumn get recipeName => text()();
  TextColumn get cookedOn => text()();
  IntColumn get servings => integer()();
  TextColumn get notes => text().nullable()();

  /// Comma-separated ids of the people who cooked it (empty when not recorded).
  TextColumn get preparedBy => text().withDefault(const Constant(''))();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Cooking-log edits not yet on the server, replayed in `id` order. Entries are never edited, only logged or
/// deleted, so there is nothing to conflict: a command is accepted, already done (404 on a delete), or refused.
@DataClassName('CookingLogOutboxRow')
class CookingLogOutboxCommands extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// A `CookingLogCommandType` name.
  TextColumn get type => text()();
  TextColumn get entryId => text()();
  TextColumn get payload => text()();
  TextColumn get idempotencyKey => text()();

  /// `pending` or `rejected`. A rejected command blocks later commands for the same entry until dismissed.
  TextColumn get status => text().withDefault(const Constant('pending'))();
  TextColumn get errorMessage => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
}

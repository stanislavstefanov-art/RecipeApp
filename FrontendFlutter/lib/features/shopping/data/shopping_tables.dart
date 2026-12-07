import 'package:drift/drift.dart';

@DataClassName('ShoppingListRow')
class ShoppingLists extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get householdId => text().nullable()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('ShoppingItemRow')
class ShoppingItems extends Table {
  TextColumn get id => text()();
  TextColumn get listId => text()();
  TextColumn get productName => text()();
  RealColumn get quantity => real()();
  TextColumn get unit => text()();
  BoolColumn get isPurchased => boolean().withDefault(const Constant(false))();
  TextColumn get notes => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Shopping edits made on the phone that have not reached the server yet, replayed in `id` order. Unlike recipe
/// edits there are no conflicts: bought/not-bought and removals are states that converge, so a command is either
/// accepted, treated as already done (404 on a removal), or refused and parked until the user dismisses it.
@DataClassName('ShoppingOutboxRow')
class ShoppingOutboxCommands extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// A `ShoppingCommandType` name.
  TextColumn get type => text()();
  TextColumn get listId => text()();
  TextColumn get itemId => text().nullable()();
  TextColumn get payload => text()();
  TextColumn get idempotencyKey => text()();

  /// `pending` or `rejected`. A rejected command blocks later commands for the same list until dismissed.
  TextColumn get status => text().withDefault(const Constant('pending'))();
  TextColumn get errorMessage => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
}

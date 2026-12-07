import 'package:drift/drift.dart';

/// One expense. The id is chosen on the phone and is the server's id too, so a retried request never records it twice.
/// Money is stored as whole cents so sums never drift; [expenseDate] is a plain date (`yyyy-MM-dd`).
@DataClassName('ExpenseRow')
class ExpenseEntries extends Table {
  TextColumn get id => text()();
  TextColumn get householdId => text().nullable()();
  IntColumn get amountCents => integer()();
  TextColumn get currency => text()();
  TextColumn get expenseDate => text()();
  IntColumn get category => integer()();
  TextColumn get description => text().withDefault(const Constant(''))();
  IntColumn get sourceType => integer().withDefault(const Constant(1))();
  TextColumn get sourceReferenceId => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Expense edits not yet on the server, replayed in `id` order. Expenses are never edited, only recorded or deleted, so
/// there is nothing to conflict: a command is accepted, already done (404 on a delete), or refused.
@DataClassName('ExpenseOutboxRow')
class ExpenseOutboxCommands extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// An `ExpenseCommandType` name.
  TextColumn get type => text()();
  TextColumn get expenseId => text()();
  TextColumn get payload => text()();
  TextColumn get idempotencyKey => text()();

  /// `pending` or `rejected`. A rejected command blocks later commands for the same expense until dismissed.
  TextColumn get status => text().withDefault(const Constant('pending'))();
  TextColumn get errorMessage => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
}

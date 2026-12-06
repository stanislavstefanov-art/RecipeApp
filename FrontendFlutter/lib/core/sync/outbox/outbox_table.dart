import 'package:drift/drift.dart';

/// Edits made on the phone that have not reached the server yet, replayed in `id` order.
@DataClassName('OutboxRow')
class OutboxCommands extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// One of the `OutboxType` names.
  TextColumn get type => text()();
  TextColumn get recipeId => text()();

  /// The ingredient/step the command is about; null for recipe-level commands. Identifies an "edit chain".
  TextColumn get targetId => text().nullable()();
  TextColumn get payload => text()();
  TextColumn get idempotencyKey => text()();

  /// `pending`, `conflict`, `rejected` or `stale`. Anything but `pending` blocks later commands for the same recipe.
  TextColumn get status => text().withDefault(const Constant('pending'))();
  TextColumn get errorCode => text().nullable()();
  TextColumn get errorMessage => text().nullable()();

  /// The server's version of the recipe (JSON) captured when a 409 came back; used by the conflict screen.
  TextColumn get serverSnapshot => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get firstSentAt => dateTime().nullable()();
}

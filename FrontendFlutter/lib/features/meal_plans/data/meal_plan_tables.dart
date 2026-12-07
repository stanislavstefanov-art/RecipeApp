import 'package:drift/drift.dart';

@DataClassName('MealPlanRow')
class MealPlans extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get householdId => text().nullable()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// One planned meal. [plannedDate] is a plain date (`yyyy-MM-dd`); [people] is the assigned persons' names, comma
/// separated, for display only (persons themselves arrive with FL-7).
@DataClassName('MealPlanEntryRow')
class MealPlanEntries extends Table {
  TextColumn get id => text()();
  TextColumn get planId => text()();
  TextColumn get recipeId => text()();
  TextColumn get recipeName => text()();
  TextColumn get saladRecipeName => text().nullable()();
  TextColumn get plannedDate => text()();
  IntColumn get mealType => integer()();
  IntColumn get scope => integer()();
  TextColumn get people => text().withDefault(const Constant(''))();

  /// The assigned persons' ids, comma separated (to tell who already has a meal in a slot).
  TextColumn get personIds => text().withDefault(const Constant(''))();

  /// One entry per person: a JSON list of `MealPlanAssignment` (what each person eats, how much, and notes).
  TextColumn get assignments => text().withDefault(const Constant('[]'))();

  @override
  Set<Column> get primaryKey => {id};
}

/// Meal plan edits not yet on the server, replayed in `id` order. Removing an entry or deleting a plan is idempotent
/// (a 404 means it is already gone); swapping exchanges the two meals' slots as the server has them when it arrives.
@DataClassName('MealPlanOutboxRow')
class MealPlanOutboxCommands extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// A `MealPlanCommandType` name.
  TextColumn get type => text()();
  TextColumn get planId => text()();
  TextColumn get payload => text()();
  TextColumn get idempotencyKey => text()();

  /// `pending` or `rejected`. A rejected command blocks later commands for the same plan until dismissed.
  TextColumn get status => text().withDefault(const Constant('pending'))();
  TextColumn get errorMessage => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
}

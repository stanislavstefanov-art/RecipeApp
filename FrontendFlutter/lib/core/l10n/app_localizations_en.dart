// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Recipes';

  @override
  String get navRecipes => 'Recipes';

  @override
  String get navSettings => 'Settings';

  @override
  String get commonLoading => 'Loading…';

  @override
  String get commonError => 'Error';

  @override
  String get commonRetry => 'Retry';

  @override
  String get authSignIn => 'Sign in';

  @override
  String get authSignUp => 'Sign up';

  @override
  String get authEmail => 'Email';

  @override
  String get authPassword => 'Password';

  @override
  String get authDisplayName => 'Display name';

  @override
  String get authNoAccount => 'Don\'t have an account?';

  @override
  String get authHaveAccount => 'Already have an account?';

  @override
  String get authWelcomeBack => 'Welcome back';

  @override
  String get authWelcome => 'Create your account';

  @override
  String get authLogout => 'Log out';

  @override
  String get validationRequired => 'This field is required.';

  @override
  String get validationEmail => 'Please enter a valid email address.';

  @override
  String validationMinLength(int min) {
    return 'Minimum length is $min characters.';
  }

  @override
  String validationMaxLength(int max) {
    return 'Maximum length is $max characters.';
  }

  @override
  String get validationPasswordLetter =>
      'Password must contain at least one letter.';

  @override
  String get validationPasswordDigit =>
      'Password must contain at least one digit.';

  @override
  String get recipesTitle => 'Recipes';

  @override
  String get recipesNoRecipes => 'No recipes yet.';

  @override
  String get recipesNoRecipesDesc =>
      'Recipes you add on the web appear here after syncing.';

  @override
  String get recipesNoMatches => 'No recipes match your search.';

  @override
  String get recipesSearchHint => 'Search by name or ingredient';

  @override
  String get recipesIngredients => 'Ingredients';

  @override
  String get recipesSteps => 'Steps';

  @override
  String get recipesNoIngredients => 'No ingredients added yet.';

  @override
  String get recipesNoSteps => 'No steps added yet.';

  @override
  String get recipesSeasonality => 'Seasonality';

  @override
  String get recipesType => 'Type';

  @override
  String get recipesOrigin => 'Origin';

  @override
  String get recipesDifficulty => 'Difficulty';

  @override
  String get recipesMealsPerCook => 'Meals per cook';

  @override
  String get recipesAppropriateFor => 'Suitable for';

  @override
  String get recipesNotFound => 'This recipe is no longer available.';

  @override
  String get ratingsTitle => 'Ratings';

  @override
  String get ratingsYourRating => 'Your rating';

  @override
  String get ratingsNoRatings => 'No ratings yet.';

  @override
  String ratingsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ratings',
      one: '1 rating',
      zero: 'No ratings',
    );
    return '$_temp0';
  }

  @override
  String enumsMealType(String value) {
    String _temp0 = intl.Intl.selectLogic(value, {
      'v1': 'Breakfast',
      'v2': 'Lunch',
      'v3': 'Dinner',
      'v4': 'Snack',
      'other': '—',
    });
    return '$_temp0';
  }

  @override
  String enumsSeason(String value) {
    String _temp0 = intl.Intl.selectLogic(value, {
      'v0': 'All Year',
      'v1': 'Spring',
      'v2': 'Summer',
      'v3': 'Autumn',
      'v4': 'Winter',
      'other': '—',
    });
    return '$_temp0';
  }

  @override
  String enumsRecipeType(String value) {
    String _temp0 = intl.Intl.selectLogic(value, {
      'v1': 'Main dish',
      'v2': 'Salad',
      'v3': 'Appetizer',
      'other': '—',
    });
    return '$_temp0';
  }

  @override
  String enumsRecipeOrigin(String value) {
    String _temp0 = intl.Intl.selectLogic(value, {
      'v1': 'Home',
      'v2': 'Borrowed',
      'v3': 'Bought',
      'other': '—',
    });
    return '$_temp0';
  }

  @override
  String enumsDifficulty(String value) {
    String _temp0 = intl.Intl.selectLogic(value, {
      'v1': 'Easy',
      'v2': 'Medium',
      'v3': 'Hard',
      'other': '—',
    });
    return '$_temp0';
  }

  @override
  String get errorsRecipeNotFound => 'Recipe not found.';

  @override
  String get errorsAuthRequired => 'Please log in to continue.';

  @override
  String get errorsInvalidCredentials => 'Wrong email or password.';

  @override
  String get errorsEmailExists => 'An account with this email already exists.';

  @override
  String get errorsAuthProviderMismatch =>
      'This email is registered with a password — log in that way instead.';

  @override
  String get errorsSessionExpired =>
      'Your session has expired. Please log in again.';

  @override
  String get errorsNotAMember => 'You don\'t have access to this household.';

  @override
  String get errorsNetwork => 'Cannot reach the server. Check your connection.';

  @override
  String get errorsServerWaking =>
      'The server is starting up. Try again in a minute.';

  @override
  String get errorsUnknown => 'Something went wrong.';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsLanguage => 'Language';

  @override
  String get settingsLanguageBg => 'Български';

  @override
  String get settingsLanguageEn => 'English';

  @override
  String get settingsPullInterval => 'Check for changes every';

  @override
  String settingsHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count hours',
      one: '1 hour',
    );
    return '$_temp0';
  }

  @override
  String get settingsSync => 'Sync';

  @override
  String get settingsSyncNow => 'Sync now';

  @override
  String get syncNever => 'Not synced yet';

  @override
  String get syncRunning => 'Syncing…';

  @override
  String get syncFailed => 'Sync failed — will retry later';

  @override
  String get syncSignInNeeded => 'Sign in again to sync';

  @override
  String get syncSignInAction => 'Sign in';

  @override
  String syncMinutesAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Synced $count min ago',
      one: 'Synced 1 min ago',
      zero: 'Synced just now',
    );
    return '$_temp0';
  }

  @override
  String syncHoursAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Synced $count h ago',
      one: 'Synced 1 h ago',
    );
    return '$_temp0';
  }

  @override
  String syncDaysAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Synced $count days ago',
      one: 'Synced 1 day ago',
    );
    return '$_temp0';
  }

  @override
  String get commonSave => 'Save';

  @override
  String get commonCancel => 'Cancel';

  @override
  String get commonNotSet => 'Not set';

  @override
  String get newRecipeTitle => 'New recipe';

  @override
  String get newRecipeName => 'Recipe name';

  @override
  String get newRecipeCreate => 'Create';

  @override
  String get newRecipeNeedsSync =>
      'Sync once so the app knows your household, then try again.';

  @override
  String get editRename => 'Rename';

  @override
  String get editAddIngredient => 'Add ingredient';

  @override
  String get editEditIngredient => 'Edit ingredient';

  @override
  String get editIngredientName => 'Name';

  @override
  String get editQuantity => 'Quantity';

  @override
  String get editUnit => 'Unit';

  @override
  String get editAddStep => 'Add step';

  @override
  String get editEditStep => 'Edit step';

  @override
  String get editInstruction => 'Instruction';

  @override
  String get editDeleteRecipe => 'Delete recipe';

  @override
  String get editDeleteRecipeConfirm =>
      'Delete this recipe and everything in it?';

  @override
  String get editRemove => 'Remove';

  @override
  String get expensesTitle => 'Expenses';

  @override
  String get expensesTotal => 'Total';

  @override
  String get expensesNone => 'No expenses this month.';

  @override
  String get expensesRejectedTitle => 'Some expenses could not be saved';

  @override
  String get expenseAdd => 'Add an expense';

  @override
  String get expenseAmount => 'Amount';

  @override
  String get expenseCategory => 'Category';

  @override
  String get expenseDescription => 'Note (optional)';

  @override
  String get expenseHousehold => 'Household';

  @override
  String get expenseNeedsHousehold =>
      'Sync once so the app knows your household, then try again.';

  @override
  String get shoppingBoughtWithExpense => 'Bought, with an expense';

  @override
  String enumsExpenseCategory(String value) {
    String _temp0 = intl.Intl.selectLogic(value, {
      'v1': 'Food',
      'v2': 'Transport',
      'v3': 'Housing',
      'v4': 'Utilities',
      'v5': 'Entertainment',
      'v6': 'Health',
      'v7': 'Other',
      'other': 'Other',
    });
    return '$_temp0';
  }

  @override
  String get plansTitle => 'Meal plans';

  @override
  String get plansEmpty => 'No meal plans yet';

  @override
  String get plansEmptyDesc =>
      'Tap + to make a plan, or make one in the web app: they all show up here and can be viewed offline.';

  @override
  String plansMeals(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count meals',
      one: '1 meal',
    );
    return '$_temp0';
  }

  @override
  String get planNoMeals => 'No meals planned yet.';

  @override
  String get planToday => 'Today';

  @override
  String get planUnknownRecipe => 'A recipe that is no longer available';

  @override
  String get planSwap => 'Swap with another meal';

  @override
  String get planSwapWith => 'Swap with';

  @override
  String get planRemoveMeal => 'Remove from the plan';

  @override
  String get planDelete => 'Delete plan';

  @override
  String get planAddMeal => 'Add a meal';

  @override
  String get planMealRecipe => 'Recipe';

  @override
  String get planMealType => 'Meal';

  @override
  String get planMealWho => 'Who eats it';

  @override
  String get planNoPeople =>
      'No people are known for this household yet. Sync once, or add them in the web app.';

  @override
  String get planMealTaken => 'Someone already has a meal at that time.';

  @override
  String get peopleTitle => 'People and households';

  @override
  String get peopleEmpty => 'No households yet';

  @override
  String get peopleEmptyDesc =>
      'Create your first household with the + button, or pull down to sync.';

  @override
  String get peopleNoOne => 'Nobody in this household yet.';

  @override
  String get peopleDiet => 'Diet';

  @override
  String get peopleHealth => 'Health';

  @override
  String get peopleBorn => 'Born';

  @override
  String get peopleNotes => 'Notes';

  @override
  String get peopleNoDetails => 'No details.';

  @override
  String get commonClose => 'Close';

  @override
  String enumsDietaryPreference(String value) {
    String _temp0 = intl.Intl.selectLogic(value, {
      'v1': 'Vegetarian',
      'v2': 'Pescatarian',
      'v3': 'Vegan',
      'v4': 'High protein',
      'other': 'Other',
    });
    return '$_temp0';
  }

  @override
  String enumsHealthConcern(String value) {
    String _temp0 = intl.Intl.selectLogic(value, {
      'v1': 'Diabetes',
      'v2': 'High blood pressure',
      'v3': 'Gluten intolerance',
      'other': 'Other',
    });
    return '$_temp0';
  }

  @override
  String get planDeleteConfirm => 'Delete this meal plan?';

  @override
  String get planNotFound => 'This plan is no longer available.';

  @override
  String get plansRejectedTitle => 'Some meal plan changes could not be saved';

  @override
  String planCommandLabel(String type) {
    String _temp0 = intl.Intl.selectLogic(type, {
      'removeEntry': 'Remove meal',
      'swapEntries': 'Swap meals',
      'deletePlan': 'Delete plan',
      'addEntry': 'Add meal',
      'createPlan': 'Create plan',
      'updateAssignment': 'Edit portions',
      'other': 'Change',
    });
    return '$_temp0';
  }

  @override
  String get cookedTitle => 'I cooked this';

  @override
  String get cookedServings => 'Servings';

  @override
  String get cookedNotes => 'Notes (optional)';

  @override
  String get cookedLog => 'Log it';

  @override
  String get cookedNotNow => 'Not now';

  @override
  String get cookedLogged => 'Added to your cooking history';

  @override
  String get historyTitle => 'Cooking history';

  @override
  String get historyEmpty => 'Not cooked yet.';

  @override
  String historyServings(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count servings',
      one: '1 serving',
    );
    return '$_temp0';
  }

  @override
  String get historyWaiting => 'Waiting to sync';

  @override
  String get historyRefused => 'Could not be saved';

  @override
  String get settingsData => 'Your data';

  @override
  String get exportTitle => 'Export to LifeStyleBuddy';

  @override
  String get exportHint =>
      'Your cooking history as a file to import into LifeStyleBuddy. Importing the same file twice counts it twice.';

  @override
  String get exportEmpty => 'Nothing to export yet.';

  @override
  String get exportNeedsConnection =>
      'The export needs a connection. Try again when you are online.';

  @override
  String get imageAdd => 'Add photo';

  @override
  String get imageChange => 'Change photo';

  @override
  String get imageRemove => 'Remove photo';

  @override
  String get imageCamera => 'Take a photo';

  @override
  String get imageGallery => 'Choose from gallery';

  @override
  String get imageNeedsConnection =>
      'Photos need a connection. Try again when you are online.';

  @override
  String get imageSyncFirst => 'Sync this recipe first, then add a photo.';

  @override
  String get editDeleteMyRating => 'Remove my rating';

  @override
  String get editMoveUp => 'Move up';

  @override
  String get editMoveDown => 'Move down';

  @override
  String get editRate => 'Tap a star to rate';

  @override
  String get validationNumber => 'Enter a number greater than zero.';

  @override
  String syncChangesWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count changes waiting to sync',
      one: '1 change waiting to sync',
    );
    return '$_temp0';
  }

  @override
  String syncNeedsAttention(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count changes need your attention',
      one: '1 change needs your attention',
    );
    return '$_temp0';
  }

  @override
  String get syncReview => 'Review';

  @override
  String get recipeWaiting => 'Waiting to sync';

  @override
  String get recipeNeedsAttention => 'Needs attention';

  @override
  String get conflictsTitle => 'Changes needing attention';

  @override
  String get conflictsEmpty => 'Nothing needs your attention.';

  @override
  String conflictsRecipe(String name) {
    return 'Recipe: $name';
  }

  @override
  String get conflictsYourChange => 'Your change';

  @override
  String get conflictsServerNow => 'On the server now';

  @override
  String get conflictsKeepMine => 'Keep mine';

  @override
  String get conflictsKeepServer => 'Keep server';

  @override
  String get conflictsDiscard => 'Discard';

  @override
  String get conflictsNeedsConnection =>
      'Connect to the internet to resolve this.';

  @override
  String get conflictKindConflict => 'Someone else changed this too';

  @override
  String get conflictKindRejected => 'The server did not accept this';

  @override
  String get conflictKindStale => 'Not confirmed for 30 days';

  @override
  String commandLabel(String type) {
    String _temp0 = intl.Intl.selectLogic(type, {
      'createRecipe': 'New recipe',
      'rename': 'Rename',
      'setType': 'Type',
      'setOrigin': 'Origin',
      'setDifficulty': 'Difficulty',
      'setMealsPerCook': 'Meals per cook',
      'setSeasonality': 'Seasonality',
      'setSuitableMealTypes': 'Suitable for',
      'addIngredient': 'Add ingredient',
      'updateIngredient': 'Change ingredient',
      'addStep': 'Add step',
      'updateStep': 'Change step',
      'moveStep': 'Move step',
      'rate': 'Rating',
      'deleteRecipe': 'Delete recipe',
      'removeIngredient': 'Remove ingredient',
      'removeStep': 'Remove step',
      'deleteRating': 'Remove my rating',
      'other': 'Change',
    });
    return '$_temp0';
  }

  @override
  String get voiceListening => 'Listening…';

  @override
  String get voiceUnavailable => 'Voice input isn\'t available right now.';

  @override
  String get voiceReadFailed => 'Could not read this aloud.';

  @override
  String get voiceNotUnderstood => 'Sorry, I didn\'t understand that command';

  @override
  String get voiceDictate => 'Dictate';

  @override
  String get cookStart => 'Cook';

  @override
  String cookStepOf(int n, int total) {
    return 'Step $n of $total';
  }

  @override
  String get cookBack => 'Back';

  @override
  String get cookNext => 'Next';

  @override
  String get cookFinish => 'Finish';

  @override
  String get cookNoSteps => 'This recipe has no steps yet.';

  @override
  String get cookReadAloud => 'Read this step aloud';

  @override
  String get cookStopReading => 'Stop reading';

  @override
  String get cookVoiceCommand => 'Voice command';

  @override
  String get settingsCooking => 'Cooking mode';

  @override
  String get settingsCookingReadAloud => 'Read each step aloud';

  @override
  String get settingsCookingReadAloudHint =>
      'Off by default: cooking mode stays quiet unless you tap the speaker or say \"repeat\".';

  @override
  String get shoppingTitle => 'Shopping lists';

  @override
  String get shoppingNoLists => 'No shopping lists yet';

  @override
  String get shoppingNoListsDesc =>
      'Tap + to start one. It works offline and syncs later.';

  @override
  String get shoppingNewList => 'New list';

  @override
  String get shoppingListName => 'List name';

  @override
  String shoppingItemsLeft(int open, int total) {
    return '$open of $total left';
  }

  @override
  String get shoppingAddItem => 'Add item';

  @override
  String get shoppingToBuyHeader => 'To buy';

  @override
  String get shoppingBoughtHeader => 'Bought';

  @override
  String get shoppingNoItems => 'Nothing on this list yet.';

  @override
  String get shoppingRemoveItem => 'Remove';

  @override
  String get shoppingDeleteList => 'Delete list';

  @override
  String get shoppingDeleteConfirm => 'Delete this list and everything on it?';

  @override
  String get shoppingNotFound => 'This list is no longer available.';

  @override
  String get shoppingRejectedTitle =>
      'Some shopping changes could not be saved';

  @override
  String get shoppingDismiss => 'Dismiss';

  @override
  String get shoppingNeedsSync =>
      'Sync once so the app knows your household, then try again.';

  @override
  String shoppingCommandLabel(String type) {
    String _temp0 = intl.Intl.selectLogic(type, {
      'createList': 'New list',
      'addItem': 'Add item',
      'setPurchased': 'Bought / not bought',
      'removeItem': 'Remove item',
      'deleteList': 'Delete list',
      'purchaseWithExpense': 'Bought, with an expense',
      'other': 'Change',
    });
    return '$_temp0';
  }

  @override
  String get receiptScan => 'Scan a receipt';

  @override
  String get insightsTitle => 'Spending insights';

  @override
  String get insightsFindings => 'What stands out';

  @override
  String get insightsRecommendations => 'Suggestions';

  @override
  String get insightsNeedsReview =>
      'The assistant is not sure about this one, so check the figures yourself.';

  @override
  String substituteTitle(String name) {
    return 'Substitutes for $name';
  }

  @override
  String get substituteFor => 'Find a substitute';

  @override
  String get substituteUse => 'Use this';

  @override
  String get substituteNone => 'No substitutes found.';

  @override
  String get importTitle => 'Import a recipe';

  @override
  String get importFromText => 'Paste the recipe text';

  @override
  String get importFromUrl => 'Or the address of a web page';

  @override
  String get importRead => 'Read the recipe';

  @override
  String get importCreate => 'Create this recipe';

  @override
  String get importReview =>
      'Check this over: the assistant is not sure it read everything correctly.';

  @override
  String get importIngredients => 'Ingredients';

  @override
  String get importSteps => 'Steps';

  @override
  String get importNothing => 'Nothing could be read from that.';

  @override
  String get importAction => 'Import a recipe';

  @override
  String get importNeedsSync =>
      'Sync once so the app knows your household, then try again.';

  @override
  String get aiTools => 'AI tools';

  @override
  String get aiCritique => 'Critique this recipe';

  @override
  String get aiNutrition => 'Nutrition estimate';

  @override
  String get aiScale => 'Scale the servings';

  @override
  String get aiCalories => 'Calories';

  @override
  String get aiProtein => 'Protein';

  @override
  String get aiCarbs => 'Carbohydrates';

  @override
  String get aiFat => 'Fat';

  @override
  String get aiFiber => 'Fibre';

  @override
  String get aiServingsFrom => 'Servings now';

  @override
  String get aiServingsTo => 'Servings wanted';

  @override
  String get aiScaleGo => 'Scale';

  @override
  String aiScaledFor(int n) {
    return 'For $n servings:';
  }

  @override
  String get suggestTitle => 'Suggest a plan';

  @override
  String get suggestName => 'Plan name';

  @override
  String get suggestDays => 'Days';

  @override
  String get suggestStart => 'Starts';

  @override
  String get suggestMeals => 'Meals';

  @override
  String get suggestModeSingle => 'Quick suggestion';

  @override
  String get suggestModeMulti => 'Several assistants';

  @override
  String get suggestModeReviewed => 'Reviewed, with checks';

  @override
  String get suggestGo => 'Suggest';

  @override
  String get suggestAccept => 'Create this plan';

  @override
  String get suggestApprove => 'Approve and create';

  @override
  String get suggestNotes => 'Review notes (only if asked)';

  @override
  String get suggestNone => 'No meals were suggested.';

  @override
  String get suggestChecks => 'Checks';

  @override
  String suggestBlocked(String reason) {
    return 'The checks stopped this plan: $reason';
  }

  @override
  String get suggestNeedsHousehold =>
      'Sync once so the app knows your household, then try again.';

  @override
  String get suggestUnknownRecipe => 'A recipe you don\'t have yet';

  @override
  String get shoppingFill => 'Add from a recipe or plan';

  @override
  String get shoppingFillRecipe => 'Recipe';

  @override
  String get shoppingFillPlan => 'Meal plan';

  @override
  String get shoppingFillGo => 'Add';

  @override
  String get shoppingFillDone => 'Added to the list.';

  @override
  String get planNew => 'New plan';

  @override
  String get planNewName => 'Plan name';

  @override
  String get planNewCreate => 'Create';

  @override
  String get planNeedsHousehold =>
      'Sync once so the app knows your household, then try again.';

  @override
  String get peopleNewHousehold => 'New household';

  @override
  String get peopleHouseholdName => 'Household name';

  @override
  String get peopleAddPerson => 'Add person';

  @override
  String get peopleAddExisting => 'Add someone from another household';

  @override
  String get peopleNoOthers => 'Everyone is already in this household.';

  @override
  String get peopleName => 'Name';

  @override
  String get peopleGender => 'Gender';

  @override
  String get peopleDeleteHousehold => 'Delete household';

  @override
  String get peopleDeleteHouseholdConfirm =>
      'Delete this household? Its meal plans, shopping lists and people will no longer be reachable.';

  @override
  String get peopleDeletePerson => 'Delete person';

  @override
  String get peopleDeletePersonConfirm => 'Delete this person?';

  @override
  String get peopleDone => 'Saved.';

  @override
  String enumsGender(String value) {
    String _temp0 = intl.Intl.selectLogic(value, {
      'v1': 'Male',
      'v2': 'Female',
      'v3': 'Other',
      'other': 'Other',
    });
    return '$_temp0';
  }

  @override
  String get planEditPeople => 'Edit portions and notes';

  @override
  String get planWhose => 'Whose meal?';

  @override
  String get planAssignedRecipe => 'Recipe';

  @override
  String get planPortion => 'Portion multiplier';

  @override
  String get planNotes => 'Notes';

  @override
  String get suggestSource => 'Recipe source';

  @override
  String get suggestSourceAll => 'All recipes';

  @override
  String get suggestSourceManual => 'Created by hand only';

  @override
  String get suggestSourceImported => 'Imported only';

  @override
  String get suggestOrigin => 'Recipe kind';

  @override
  String get suggestOriginAll => 'All';

  @override
  String get suggestPriority => 'Ingredients to use up';

  @override
  String get suggestPriorityHint => 'Recipes that use these are preferred.';

  @override
  String suggestWho(String meal) {
    return 'Who eats: $meal';
  }

  @override
  String get statsTitle => 'Cooking stats';

  @override
  String get statsDescription => 'How often you cooked each recipe.';

  @override
  String get statsEmpty =>
      'Nothing cooked yet. Tap \"I cooked this\" on a recipe.';

  @override
  String get statsLastCooked => 'Last cooked';

  @override
  String statsTimes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count times',
      one: '1 time',
    );
    return '$_temp0';
  }

  @override
  String get unitsTitle => 'Measurement units';

  @override
  String get unitsAdd => 'Add a unit';

  @override
  String get unitsName => 'Name, e.g. gram';

  @override
  String get unitsAbbreviation => 'Short, e.g. g';

  @override
  String get unitsAddAction => 'Add';

  @override
  String get unitsDelete => 'Delete';

  @override
  String get unitsEmpty => 'No units yet.';

  @override
  String unitsConfirmDelete(String name) {
    return 'Delete the unit \"$name\"?';
  }

  @override
  String get settingsTheme => 'Colour theme';

  @override
  String settingsThemeName(String id) {
    String _temp0 = intl.Intl.selectLogic(id, {
      'warm': 'Warm & Earthy',
      'fresh': 'Fresh & Green',
      'indigo': 'Indigo Modern',
      'other': '$id',
    });
    return '$_temp0';
  }

  @override
  String get cookedBy => 'Cooked by';

  @override
  String historyBy(String names) {
    return 'By $names';
  }

  @override
  String get settingsClearData => 'Clear all my data';

  @override
  String get settingsClearDataAction => 'Delete everything';

  @override
  String get settingsClearDataWarning =>
      'This will permanently delete all your recipes, people, households, meal plans, shopping lists and expenses. This cannot be undone. Are you sure?';

  @override
  String get settingsClearDataDone => 'All your data was deleted.';

  @override
  String get filterTitle => 'Filters';

  @override
  String get filterType => 'Type';

  @override
  String get filterAll => 'All';

  @override
  String get filterSource => 'Source';

  @override
  String get filterSourceManual => 'Created by hand';

  @override
  String get filterSourceImported => 'Imported';

  @override
  String get filterOrigin => 'Kind';

  @override
  String get filterStars => 'Rating';

  @override
  String filterStarsUp(int n) {
    return '$n stars and up';
  }

  @override
  String get filterApply => 'Show';

  @override
  String get filterClear => 'Clear filters';

  @override
  String get cookTimer => 'Timer';

  @override
  String get cookTimerStart => 'Start';

  @override
  String get cookTimerCustom => 'Minutes';

  @override
  String cookTimerMinutes(int n) {
    return '$n min';
  }

  @override
  String cookTimerSeconds(int n) {
    return '$n s';
  }

  @override
  String cookTimerHint(String label) {
    return 'Start $label timer';
  }

  @override
  String cookTimerDone(String label) {
    return 'Timer finished: $label';
  }

  @override
  String get cookTimerLeave =>
      'A timer is still running. If you leave now it stops.';

  @override
  String get cookTimerLeaveAction => 'Leave';

  @override
  String get homeToday => 'Today';

  @override
  String get homeCook => 'Cook';

  @override
  String get homeShopping => 'Shopping';

  @override
  String get settingsBrightness => 'Light or dark';

  @override
  String get settingsBrightnessSystem => 'Phone';

  @override
  String get settingsBrightnessLight => 'Light';

  @override
  String get settingsBrightnessDark => 'Dark';

  @override
  String get homePeople => 'People';

  @override
  String get homeStats => 'Statistics';

  @override
  String get homePickRecipe => 'Pick a recipe';

  @override
  String get statsTabOverview => 'Overview';

  @override
  String get statsTabRanking => 'Ranking';

  @override
  String get statsTabCalendar => 'Calendar';

  @override
  String get statsTabBreakdown => 'Breakdown';

  @override
  String get statsPeriodWeek => 'Week';

  @override
  String get statsPeriodMonth => 'Month';

  @override
  String get statsPeriodYear => 'Year';

  @override
  String get statsPeriodAll => 'All time';

  @override
  String get statsPeriodPrevious => 'Earlier';

  @override
  String get statsPeriodNext => 'Later';

  @override
  String get statsKpiTimes => 'times cooked';

  @override
  String get statsKpiRecipes => 'different recipes';

  @override
  String get statsKpiServings => 'servings';

  @override
  String get statsKpiStreak => 'longest streak';

  @override
  String statsDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String statsStreakNow(String days) {
    return 'now: $days';
  }

  @override
  String statsMore(int count) {
    return '$count more than before';
  }

  @override
  String statsLess(int count) {
    return '$count fewer than before';
  }

  @override
  String get statsSame => 'same as before';

  @override
  String get statsByDay => 'BY DAY';

  @override
  String get statsByWeek => 'BY WEEK';

  @override
  String get statsByMonth => 'BY MONTH';

  @override
  String get statsByYear => 'BY YEAR';

  @override
  String get statsMostCooked => 'MOST COOKED';

  @override
  String statsForgottenNudge(String name, String days) {
    return '$name has not been cooked for $days.';
  }

  @override
  String get statsOpenRecipe => 'Open recipe';

  @override
  String get statsSortMost => 'Most cooked';

  @override
  String get statsSortForgotten => 'Forgotten';

  @override
  String get statsSortNew => 'New';

  @override
  String get statsSortBest => 'Best rated';

  @override
  String get statsFilterType => 'Type';

  @override
  String get statsFilterOrigin => 'Cuisine';

  @override
  String get statsFilterCook => 'Who';

  @override
  String get statsFilterAny => 'all';

  @override
  String get statsFilterClear => 'Clear filters';

  @override
  String statsLastOn(String date) {
    return 'last $date';
  }

  @override
  String statsFirstOn(String date) {
    return 'first $date';
  }

  @override
  String get statsNothingInPeriod => 'Nothing cooked in this period.';

  @override
  String get statsNothingMatches => 'Nothing matches these filters.';

  @override
  String statsDaysWithCooking(int cooked, int total) {
    return '$cooked of $total days with cooking';
  }

  @override
  String statsStreakChip(String days) {
    return 'streak: $days';
  }

  @override
  String get statsPickDay => 'Tap a day to see what was cooked.';

  @override
  String statsServings(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count servings',
      one: '1 serving',
    );
    return '$_temp0';
  }

  @override
  String statsCookedBy(String names) {
    return 'cooked by $names';
  }

  @override
  String get statsByType => 'BY DISH TYPE';

  @override
  String get statsByCook => 'WHO COOKS';

  @override
  String get statsByWeekday => 'BY WEEKDAY';

  @override
  String get statsByOrigin => 'CUISINE';

  @override
  String get statsUnknown => 'Not recorded';

  @override
  String get statsTimesShort => 'times';
}

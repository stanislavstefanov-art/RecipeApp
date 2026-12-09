import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_bg.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('bg'),
    Locale('en'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Recipes'**
  String get appTitle;

  /// No description provided for @navRecipes.
  ///
  /// In en, this message translates to:
  /// **'Recipes'**
  String get navRecipes;

  /// No description provided for @navSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get navSettings;

  /// No description provided for @commonLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading…'**
  String get commonLoading;

  /// No description provided for @commonError.
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get commonError;

  /// No description provided for @commonRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get commonRetry;

  /// No description provided for @authSignIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get authSignIn;

  /// No description provided for @authSignUp.
  ///
  /// In en, this message translates to:
  /// **'Sign up'**
  String get authSignUp;

  /// No description provided for @authEmail.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get authEmail;

  /// No description provided for @authPassword.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get authPassword;

  /// No description provided for @authDisplayName.
  ///
  /// In en, this message translates to:
  /// **'Display name'**
  String get authDisplayName;

  /// No description provided for @authNoAccount.
  ///
  /// In en, this message translates to:
  /// **'Don\'t have an account?'**
  String get authNoAccount;

  /// No description provided for @authHaveAccount.
  ///
  /// In en, this message translates to:
  /// **'Already have an account?'**
  String get authHaveAccount;

  /// No description provided for @authWelcomeBack.
  ///
  /// In en, this message translates to:
  /// **'Welcome back'**
  String get authWelcomeBack;

  /// No description provided for @authWelcome.
  ///
  /// In en, this message translates to:
  /// **'Create your account'**
  String get authWelcome;

  /// No description provided for @authLogout.
  ///
  /// In en, this message translates to:
  /// **'Log out'**
  String get authLogout;

  /// No description provided for @validationRequired.
  ///
  /// In en, this message translates to:
  /// **'This field is required.'**
  String get validationRequired;

  /// No description provided for @validationEmail.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid email address.'**
  String get validationEmail;

  /// No description provided for @validationMinLength.
  ///
  /// In en, this message translates to:
  /// **'Minimum length is {min} characters.'**
  String validationMinLength(int min);

  /// No description provided for @validationMaxLength.
  ///
  /// In en, this message translates to:
  /// **'Maximum length is {max} characters.'**
  String validationMaxLength(int max);

  /// No description provided for @validationPasswordLetter.
  ///
  /// In en, this message translates to:
  /// **'Password must contain at least one letter.'**
  String get validationPasswordLetter;

  /// No description provided for @validationPasswordDigit.
  ///
  /// In en, this message translates to:
  /// **'Password must contain at least one digit.'**
  String get validationPasswordDigit;

  /// No description provided for @recipesTitle.
  ///
  /// In en, this message translates to:
  /// **'Recipes'**
  String get recipesTitle;

  /// No description provided for @recipesNoRecipes.
  ///
  /// In en, this message translates to:
  /// **'No recipes yet.'**
  String get recipesNoRecipes;

  /// No description provided for @recipesNoRecipesDesc.
  ///
  /// In en, this message translates to:
  /// **'Recipes you add on the web appear here after syncing.'**
  String get recipesNoRecipesDesc;

  /// No description provided for @recipesNoMatches.
  ///
  /// In en, this message translates to:
  /// **'No recipes match your search.'**
  String get recipesNoMatches;

  /// No description provided for @recipesSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search by name or ingredient'**
  String get recipesSearchHint;

  /// No description provided for @recipesIngredients.
  ///
  /// In en, this message translates to:
  /// **'Ingredients'**
  String get recipesIngredients;

  /// No description provided for @recipesSteps.
  ///
  /// In en, this message translates to:
  /// **'Steps'**
  String get recipesSteps;

  /// No description provided for @recipesNoIngredients.
  ///
  /// In en, this message translates to:
  /// **'No ingredients added yet.'**
  String get recipesNoIngredients;

  /// No description provided for @recipesNoSteps.
  ///
  /// In en, this message translates to:
  /// **'No steps added yet.'**
  String get recipesNoSteps;

  /// No description provided for @recipesSeasonality.
  ///
  /// In en, this message translates to:
  /// **'Seasonality'**
  String get recipesSeasonality;

  /// No description provided for @recipesType.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get recipesType;

  /// No description provided for @recipesOrigin.
  ///
  /// In en, this message translates to:
  /// **'Origin'**
  String get recipesOrigin;

  /// No description provided for @recipesDifficulty.
  ///
  /// In en, this message translates to:
  /// **'Difficulty'**
  String get recipesDifficulty;

  /// No description provided for @recipesMealsPerCook.
  ///
  /// In en, this message translates to:
  /// **'Meals per cook'**
  String get recipesMealsPerCook;

  /// No description provided for @recipesAppropriateFor.
  ///
  /// In en, this message translates to:
  /// **'Suitable for'**
  String get recipesAppropriateFor;

  /// No description provided for @recipesNotFound.
  ///
  /// In en, this message translates to:
  /// **'This recipe is no longer available.'**
  String get recipesNotFound;

  /// No description provided for @ratingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Ratings'**
  String get ratingsTitle;

  /// No description provided for @ratingsYourRating.
  ///
  /// In en, this message translates to:
  /// **'Your rating'**
  String get ratingsYourRating;

  /// No description provided for @ratingsNoRatings.
  ///
  /// In en, this message translates to:
  /// **'No ratings yet.'**
  String get ratingsNoRatings;

  /// No description provided for @ratingsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No ratings} =1{1 rating} other{{count} ratings}}'**
  String ratingsCount(int count);

  /// No description provided for @enumsMealType.
  ///
  /// In en, this message translates to:
  /// **'{value, select, v1{Breakfast} v2{Lunch} v3{Dinner} v4{Snack} other{—}}'**
  String enumsMealType(String value);

  /// No description provided for @enumsSeason.
  ///
  /// In en, this message translates to:
  /// **'{value, select, v0{All Year} v1{Spring} v2{Summer} v3{Autumn} v4{Winter} other{—}}'**
  String enumsSeason(String value);

  /// No description provided for @enumsRecipeType.
  ///
  /// In en, this message translates to:
  /// **'{value, select, v1{Main dish} v2{Salad} v3{Appetizer} other{—}}'**
  String enumsRecipeType(String value);

  /// No description provided for @enumsRecipeOrigin.
  ///
  /// In en, this message translates to:
  /// **'{value, select, v1{Home} v2{Borrowed} v3{Bought} other{—}}'**
  String enumsRecipeOrigin(String value);

  /// No description provided for @enumsDifficulty.
  ///
  /// In en, this message translates to:
  /// **'{value, select, v1{Easy} v2{Medium} v3{Hard} other{—}}'**
  String enumsDifficulty(String value);

  /// No description provided for @errorsRecipeNotFound.
  ///
  /// In en, this message translates to:
  /// **'Recipe not found.'**
  String get errorsRecipeNotFound;

  /// No description provided for @errorsAuthRequired.
  ///
  /// In en, this message translates to:
  /// **'Please log in to continue.'**
  String get errorsAuthRequired;

  /// No description provided for @errorsInvalidCredentials.
  ///
  /// In en, this message translates to:
  /// **'Wrong email or password.'**
  String get errorsInvalidCredentials;

  /// No description provided for @errorsEmailExists.
  ///
  /// In en, this message translates to:
  /// **'An account with this email already exists.'**
  String get errorsEmailExists;

  /// No description provided for @errorsAuthProviderMismatch.
  ///
  /// In en, this message translates to:
  /// **'This email is registered with a password — log in that way instead.'**
  String get errorsAuthProviderMismatch;

  /// No description provided for @errorsSessionExpired.
  ///
  /// In en, this message translates to:
  /// **'Your session has expired. Please log in again.'**
  String get errorsSessionExpired;

  /// No description provided for @errorsNotAMember.
  ///
  /// In en, this message translates to:
  /// **'You don\'t have access to this household.'**
  String get errorsNotAMember;

  /// No description provided for @errorsNetwork.
  ///
  /// In en, this message translates to:
  /// **'Cannot reach the server. Check your connection.'**
  String get errorsNetwork;

  /// No description provided for @errorsServerWaking.
  ///
  /// In en, this message translates to:
  /// **'The server is starting up. Try again in a minute.'**
  String get errorsServerWaking;

  /// No description provided for @errorsUnknown.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong.'**
  String get errorsUnknown;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @settingsLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get settingsLanguage;

  /// No description provided for @settingsLanguageBg.
  ///
  /// In en, this message translates to:
  /// **'Български'**
  String get settingsLanguageBg;

  /// No description provided for @settingsLanguageEn.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get settingsLanguageEn;

  /// No description provided for @settingsPullInterval.
  ///
  /// In en, this message translates to:
  /// **'Check for changes every'**
  String get settingsPullInterval;

  /// No description provided for @settingsHours.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 hour} other{{count} hours}}'**
  String settingsHours(int count);

  /// No description provided for @settingsSync.
  ///
  /// In en, this message translates to:
  /// **'Sync'**
  String get settingsSync;

  /// No description provided for @settingsSyncNow.
  ///
  /// In en, this message translates to:
  /// **'Sync now'**
  String get settingsSyncNow;

  /// No description provided for @syncNever.
  ///
  /// In en, this message translates to:
  /// **'Not synced yet'**
  String get syncNever;

  /// No description provided for @syncRunning.
  ///
  /// In en, this message translates to:
  /// **'Syncing…'**
  String get syncRunning;

  /// No description provided for @syncFailed.
  ///
  /// In en, this message translates to:
  /// **'Sync failed — will retry later'**
  String get syncFailed;

  /// No description provided for @syncSignInNeeded.
  ///
  /// In en, this message translates to:
  /// **'Sign in again to sync'**
  String get syncSignInNeeded;

  /// No description provided for @syncSignInAction.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get syncSignInAction;

  /// No description provided for @syncMinutesAgo.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Synced just now} =1{Synced 1 min ago} other{Synced {count} min ago}}'**
  String syncMinutesAgo(int count);

  /// No description provided for @syncHoursAgo.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Synced 1 h ago} other{Synced {count} h ago}}'**
  String syncHoursAgo(int count);

  /// No description provided for @syncDaysAgo.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Synced 1 day ago} other{Synced {count} days ago}}'**
  String syncDaysAgo(int count);

  /// No description provided for @commonSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get commonSave;

  /// No description provided for @commonCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get commonCancel;

  /// No description provided for @commonNotSet.
  ///
  /// In en, this message translates to:
  /// **'Not set'**
  String get commonNotSet;

  /// No description provided for @newRecipeTitle.
  ///
  /// In en, this message translates to:
  /// **'New recipe'**
  String get newRecipeTitle;

  /// No description provided for @newRecipeName.
  ///
  /// In en, this message translates to:
  /// **'Recipe name'**
  String get newRecipeName;

  /// No description provided for @newRecipeCreate.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get newRecipeCreate;

  /// No description provided for @newRecipeNeedsSync.
  ///
  /// In en, this message translates to:
  /// **'Sync once so the app knows your household, then try again.'**
  String get newRecipeNeedsSync;

  /// No description provided for @editRename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get editRename;

  /// No description provided for @editAddIngredient.
  ///
  /// In en, this message translates to:
  /// **'Add ingredient'**
  String get editAddIngredient;

  /// No description provided for @editEditIngredient.
  ///
  /// In en, this message translates to:
  /// **'Edit ingredient'**
  String get editEditIngredient;

  /// No description provided for @editIngredientName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get editIngredientName;

  /// No description provided for @editQuantity.
  ///
  /// In en, this message translates to:
  /// **'Quantity'**
  String get editQuantity;

  /// No description provided for @editUnit.
  ///
  /// In en, this message translates to:
  /// **'Unit'**
  String get editUnit;

  /// No description provided for @editAddStep.
  ///
  /// In en, this message translates to:
  /// **'Add step'**
  String get editAddStep;

  /// No description provided for @editEditStep.
  ///
  /// In en, this message translates to:
  /// **'Edit step'**
  String get editEditStep;

  /// No description provided for @editInstruction.
  ///
  /// In en, this message translates to:
  /// **'Instruction'**
  String get editInstruction;

  /// No description provided for @editDeleteRecipe.
  ///
  /// In en, this message translates to:
  /// **'Delete recipe'**
  String get editDeleteRecipe;

  /// No description provided for @editDeleteRecipeConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete this recipe and everything in it?'**
  String get editDeleteRecipeConfirm;

  /// No description provided for @editRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get editRemove;

  /// No description provided for @expensesTitle.
  ///
  /// In en, this message translates to:
  /// **'Expenses'**
  String get expensesTitle;

  /// No description provided for @expensesTotal.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get expensesTotal;

  /// No description provided for @expensesNone.
  ///
  /// In en, this message translates to:
  /// **'No expenses this month.'**
  String get expensesNone;

  /// No description provided for @expensesRejectedTitle.
  ///
  /// In en, this message translates to:
  /// **'Some expenses could not be saved'**
  String get expensesRejectedTitle;

  /// No description provided for @expenseAdd.
  ///
  /// In en, this message translates to:
  /// **'Add an expense'**
  String get expenseAdd;

  /// No description provided for @expenseAmount.
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get expenseAmount;

  /// No description provided for @expenseCategory.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get expenseCategory;

  /// No description provided for @expenseDescription.
  ///
  /// In en, this message translates to:
  /// **'Note (optional)'**
  String get expenseDescription;

  /// No description provided for @expenseHousehold.
  ///
  /// In en, this message translates to:
  /// **'Household'**
  String get expenseHousehold;

  /// No description provided for @expenseNeedsHousehold.
  ///
  /// In en, this message translates to:
  /// **'Sync once so the app knows your household, then try again.'**
  String get expenseNeedsHousehold;

  /// No description provided for @shoppingBoughtWithExpense.
  ///
  /// In en, this message translates to:
  /// **'Bought, with an expense'**
  String get shoppingBoughtWithExpense;

  /// No description provided for @enumsExpenseCategory.
  ///
  /// In en, this message translates to:
  /// **'{value, select, v1{Food} v2{Transport} v3{Housing} v4{Utilities} v5{Entertainment} v6{Health} v7{Other} other{Other}}'**
  String enumsExpenseCategory(String value);

  /// No description provided for @plansTitle.
  ///
  /// In en, this message translates to:
  /// **'Meal plans'**
  String get plansTitle;

  /// No description provided for @plansEmpty.
  ///
  /// In en, this message translates to:
  /// **'No meal plans yet'**
  String get plansEmpty;

  /// No description provided for @plansEmptyDesc.
  ///
  /// In en, this message translates to:
  /// **'Tap + to make a plan, or make one in the web app: they all show up here and can be viewed offline.'**
  String get plansEmptyDesc;

  /// No description provided for @plansMeals.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 meal} other{{count} meals}}'**
  String plansMeals(int count);

  /// No description provided for @planNoMeals.
  ///
  /// In en, this message translates to:
  /// **'No meals planned yet.'**
  String get planNoMeals;

  /// No description provided for @planToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get planToday;

  /// No description provided for @planUnknownRecipe.
  ///
  /// In en, this message translates to:
  /// **'A recipe that is no longer available'**
  String get planUnknownRecipe;

  /// No description provided for @planSwap.
  ///
  /// In en, this message translates to:
  /// **'Swap with another meal'**
  String get planSwap;

  /// No description provided for @planSwapWith.
  ///
  /// In en, this message translates to:
  /// **'Swap with'**
  String get planSwapWith;

  /// No description provided for @planRemoveMeal.
  ///
  /// In en, this message translates to:
  /// **'Remove from the plan'**
  String get planRemoveMeal;

  /// No description provided for @planDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete plan'**
  String get planDelete;

  /// No description provided for @planAddMeal.
  ///
  /// In en, this message translates to:
  /// **'Add a meal'**
  String get planAddMeal;

  /// No description provided for @planMealRecipe.
  ///
  /// In en, this message translates to:
  /// **'Recipe'**
  String get planMealRecipe;

  /// No description provided for @planMealType.
  ///
  /// In en, this message translates to:
  /// **'Meal'**
  String get planMealType;

  /// No description provided for @planMealWho.
  ///
  /// In en, this message translates to:
  /// **'Who eats it'**
  String get planMealWho;

  /// No description provided for @planNoPeople.
  ///
  /// In en, this message translates to:
  /// **'No people are known for this household yet. Sync once, or add them in the web app.'**
  String get planNoPeople;

  /// No description provided for @planMealTaken.
  ///
  /// In en, this message translates to:
  /// **'Someone already has a meal at that time.'**
  String get planMealTaken;

  /// No description provided for @peopleTitle.
  ///
  /// In en, this message translates to:
  /// **'People and households'**
  String get peopleTitle;

  /// No description provided for @peopleEmpty.
  ///
  /// In en, this message translates to:
  /// **'No households yet'**
  String get peopleEmpty;

  /// No description provided for @peopleEmptyDesc.
  ///
  /// In en, this message translates to:
  /// **'Create your first household with the + button, or pull down to sync.'**
  String get peopleEmptyDesc;

  /// No description provided for @peopleNoOne.
  ///
  /// In en, this message translates to:
  /// **'Nobody in this household yet.'**
  String get peopleNoOne;

  /// No description provided for @peopleDiet.
  ///
  /// In en, this message translates to:
  /// **'Diet'**
  String get peopleDiet;

  /// No description provided for @peopleHealth.
  ///
  /// In en, this message translates to:
  /// **'Health'**
  String get peopleHealth;

  /// No description provided for @peopleBorn.
  ///
  /// In en, this message translates to:
  /// **'Born'**
  String get peopleBorn;

  /// No description provided for @peopleNotes.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get peopleNotes;

  /// No description provided for @peopleNoDetails.
  ///
  /// In en, this message translates to:
  /// **'No details.'**
  String get peopleNoDetails;

  /// No description provided for @commonClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get commonClose;

  /// No description provided for @enumsDietaryPreference.
  ///
  /// In en, this message translates to:
  /// **'{value, select, v1{Vegetarian} v2{Pescatarian} v3{Vegan} v4{High protein} other{Other}}'**
  String enumsDietaryPreference(String value);

  /// No description provided for @enumsHealthConcern.
  ///
  /// In en, this message translates to:
  /// **'{value, select, v1{Diabetes} v2{High blood pressure} v3{Gluten intolerance} other{Other}}'**
  String enumsHealthConcern(String value);

  /// No description provided for @planDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete this meal plan?'**
  String get planDeleteConfirm;

  /// No description provided for @planNotFound.
  ///
  /// In en, this message translates to:
  /// **'This plan is no longer available.'**
  String get planNotFound;

  /// No description provided for @plansRejectedTitle.
  ///
  /// In en, this message translates to:
  /// **'Some meal plan changes could not be saved'**
  String get plansRejectedTitle;

  /// No description provided for @planCommandLabel.
  ///
  /// In en, this message translates to:
  /// **'{type, select, removeEntry{Remove meal} swapEntries{Swap meals} deletePlan{Delete plan} addEntry{Add meal} createPlan{Create plan} updateAssignment{Edit portions} other{Change}}'**
  String planCommandLabel(String type);

  /// No description provided for @cookedTitle.
  ///
  /// In en, this message translates to:
  /// **'I cooked this'**
  String get cookedTitle;

  /// No description provided for @cookedServings.
  ///
  /// In en, this message translates to:
  /// **'Servings'**
  String get cookedServings;

  /// No description provided for @cookedNotes.
  ///
  /// In en, this message translates to:
  /// **'Notes (optional)'**
  String get cookedNotes;

  /// No description provided for @cookedLog.
  ///
  /// In en, this message translates to:
  /// **'Log it'**
  String get cookedLog;

  /// No description provided for @cookedNotNow.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get cookedNotNow;

  /// No description provided for @cookedLogged.
  ///
  /// In en, this message translates to:
  /// **'Added to your cooking history'**
  String get cookedLogged;

  /// No description provided for @historyTitle.
  ///
  /// In en, this message translates to:
  /// **'Cooking history'**
  String get historyTitle;

  /// No description provided for @historyEmpty.
  ///
  /// In en, this message translates to:
  /// **'Not cooked yet.'**
  String get historyEmpty;

  /// No description provided for @historyServings.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 serving} other{{count} servings}}'**
  String historyServings(int count);

  /// No description provided for @historyWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting to sync'**
  String get historyWaiting;

  /// No description provided for @historyRefused.
  ///
  /// In en, this message translates to:
  /// **'Could not be saved'**
  String get historyRefused;

  /// No description provided for @settingsData.
  ///
  /// In en, this message translates to:
  /// **'Your data'**
  String get settingsData;

  /// No description provided for @exportTitle.
  ///
  /// In en, this message translates to:
  /// **'Export to LifeStyleBuddy'**
  String get exportTitle;

  /// No description provided for @exportHint.
  ///
  /// In en, this message translates to:
  /// **'Your cooking history as a file to import into LifeStyleBuddy. Importing the same file twice counts it twice.'**
  String get exportHint;

  /// No description provided for @exportEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing to export yet.'**
  String get exportEmpty;

  /// No description provided for @exportNeedsConnection.
  ///
  /// In en, this message translates to:
  /// **'The export needs a connection. Try again when you are online.'**
  String get exportNeedsConnection;

  /// No description provided for @imageAdd.
  ///
  /// In en, this message translates to:
  /// **'Add photo'**
  String get imageAdd;

  /// No description provided for @imageChange.
  ///
  /// In en, this message translates to:
  /// **'Change photo'**
  String get imageChange;

  /// No description provided for @imageRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove photo'**
  String get imageRemove;

  /// No description provided for @imageCamera.
  ///
  /// In en, this message translates to:
  /// **'Take a photo'**
  String get imageCamera;

  /// No description provided for @imageGallery.
  ///
  /// In en, this message translates to:
  /// **'Choose from gallery'**
  String get imageGallery;

  /// No description provided for @imageNeedsConnection.
  ///
  /// In en, this message translates to:
  /// **'Photos need a connection. Try again when you are online.'**
  String get imageNeedsConnection;

  /// No description provided for @imageSyncFirst.
  ///
  /// In en, this message translates to:
  /// **'Sync this recipe first, then add a photo.'**
  String get imageSyncFirst;

  /// No description provided for @editDeleteMyRating.
  ///
  /// In en, this message translates to:
  /// **'Remove my rating'**
  String get editDeleteMyRating;

  /// No description provided for @editMoveUp.
  ///
  /// In en, this message translates to:
  /// **'Move up'**
  String get editMoveUp;

  /// No description provided for @editMoveDown.
  ///
  /// In en, this message translates to:
  /// **'Move down'**
  String get editMoveDown;

  /// No description provided for @editRate.
  ///
  /// In en, this message translates to:
  /// **'Tap a star to rate'**
  String get editRate;

  /// No description provided for @validationNumber.
  ///
  /// In en, this message translates to:
  /// **'Enter a number greater than zero.'**
  String get validationNumber;

  /// No description provided for @syncChangesWaiting.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 change waiting to sync} other{{count} changes waiting to sync}}'**
  String syncChangesWaiting(int count);

  /// No description provided for @syncNeedsAttention.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 change needs your attention} other{{count} changes need your attention}}'**
  String syncNeedsAttention(int count);

  /// No description provided for @syncReview.
  ///
  /// In en, this message translates to:
  /// **'Review'**
  String get syncReview;

  /// No description provided for @recipeWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting to sync'**
  String get recipeWaiting;

  /// No description provided for @recipeNeedsAttention.
  ///
  /// In en, this message translates to:
  /// **'Needs attention'**
  String get recipeNeedsAttention;

  /// No description provided for @conflictsTitle.
  ///
  /// In en, this message translates to:
  /// **'Changes needing attention'**
  String get conflictsTitle;

  /// No description provided for @conflictsEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing needs your attention.'**
  String get conflictsEmpty;

  /// No description provided for @conflictsRecipe.
  ///
  /// In en, this message translates to:
  /// **'Recipe: {name}'**
  String conflictsRecipe(String name);

  /// No description provided for @conflictsYourChange.
  ///
  /// In en, this message translates to:
  /// **'Your change'**
  String get conflictsYourChange;

  /// No description provided for @conflictsServerNow.
  ///
  /// In en, this message translates to:
  /// **'On the server now'**
  String get conflictsServerNow;

  /// No description provided for @conflictsKeepMine.
  ///
  /// In en, this message translates to:
  /// **'Keep mine'**
  String get conflictsKeepMine;

  /// No description provided for @conflictsKeepServer.
  ///
  /// In en, this message translates to:
  /// **'Keep server'**
  String get conflictsKeepServer;

  /// No description provided for @conflictsDiscard.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get conflictsDiscard;

  /// No description provided for @conflictsNeedsConnection.
  ///
  /// In en, this message translates to:
  /// **'Connect to the internet to resolve this.'**
  String get conflictsNeedsConnection;

  /// No description provided for @conflictKindConflict.
  ///
  /// In en, this message translates to:
  /// **'Someone else changed this too'**
  String get conflictKindConflict;

  /// No description provided for @conflictKindRejected.
  ///
  /// In en, this message translates to:
  /// **'The server did not accept this'**
  String get conflictKindRejected;

  /// No description provided for @conflictKindStale.
  ///
  /// In en, this message translates to:
  /// **'Not confirmed for 30 days'**
  String get conflictKindStale;

  /// No description provided for @commandLabel.
  ///
  /// In en, this message translates to:
  /// **'{type, select, createRecipe{New recipe} rename{Rename} setType{Type} setOrigin{Origin} setDifficulty{Difficulty} setMealsPerCook{Meals per cook} setSeasonality{Seasonality} setSuitableMealTypes{Suitable for} addIngredient{Add ingredient} updateIngredient{Change ingredient} addStep{Add step} updateStep{Change step} moveStep{Move step} rate{Rating} deleteRecipe{Delete recipe} removeIngredient{Remove ingredient} removeStep{Remove step} deleteRating{Remove my rating} other{Change}}'**
  String commandLabel(String type);

  /// No description provided for @voiceListening.
  ///
  /// In en, this message translates to:
  /// **'Listening…'**
  String get voiceListening;

  /// No description provided for @voiceUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Voice input isn\'t available right now.'**
  String get voiceUnavailable;

  /// No description provided for @voiceReadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not read this aloud.'**
  String get voiceReadFailed;

  /// No description provided for @voiceNotUnderstood.
  ///
  /// In en, this message translates to:
  /// **'Sorry, I didn\'t understand that command'**
  String get voiceNotUnderstood;

  /// No description provided for @voiceDictate.
  ///
  /// In en, this message translates to:
  /// **'Dictate'**
  String get voiceDictate;

  /// No description provided for @cookStart.
  ///
  /// In en, this message translates to:
  /// **'Cook'**
  String get cookStart;

  /// No description provided for @cookStepOf.
  ///
  /// In en, this message translates to:
  /// **'Step {n} of {total}'**
  String cookStepOf(int n, int total);

  /// No description provided for @cookBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get cookBack;

  /// No description provided for @cookNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get cookNext;

  /// No description provided for @cookFinish.
  ///
  /// In en, this message translates to:
  /// **'Finish'**
  String get cookFinish;

  /// No description provided for @cookNoSteps.
  ///
  /// In en, this message translates to:
  /// **'This recipe has no steps yet.'**
  String get cookNoSteps;

  /// No description provided for @cookReadAloud.
  ///
  /// In en, this message translates to:
  /// **'Read this step aloud'**
  String get cookReadAloud;

  /// No description provided for @cookStopReading.
  ///
  /// In en, this message translates to:
  /// **'Stop reading'**
  String get cookStopReading;

  /// No description provided for @cookVoiceCommand.
  ///
  /// In en, this message translates to:
  /// **'Voice command'**
  String get cookVoiceCommand;

  /// No description provided for @settingsCooking.
  ///
  /// In en, this message translates to:
  /// **'Cooking mode'**
  String get settingsCooking;

  /// No description provided for @settingsCookingReadAloud.
  ///
  /// In en, this message translates to:
  /// **'Read each step aloud'**
  String get settingsCookingReadAloud;

  /// No description provided for @settingsCookingReadAloudHint.
  ///
  /// In en, this message translates to:
  /// **'Off by default: cooking mode stays quiet unless you tap the speaker or say \"repeat\".'**
  String get settingsCookingReadAloudHint;

  /// No description provided for @shoppingTitle.
  ///
  /// In en, this message translates to:
  /// **'Shopping lists'**
  String get shoppingTitle;

  /// No description provided for @shoppingNoLists.
  ///
  /// In en, this message translates to:
  /// **'No shopping lists yet'**
  String get shoppingNoLists;

  /// No description provided for @shoppingNoListsDesc.
  ///
  /// In en, this message translates to:
  /// **'Tap + to start one. It works offline and syncs later.'**
  String get shoppingNoListsDesc;

  /// No description provided for @shoppingNewList.
  ///
  /// In en, this message translates to:
  /// **'New list'**
  String get shoppingNewList;

  /// No description provided for @shoppingListName.
  ///
  /// In en, this message translates to:
  /// **'List name'**
  String get shoppingListName;

  /// No description provided for @shoppingItemsLeft.
  ///
  /// In en, this message translates to:
  /// **'{open} of {total} left'**
  String shoppingItemsLeft(int open, int total);

  /// No description provided for @shoppingAddItem.
  ///
  /// In en, this message translates to:
  /// **'Add item'**
  String get shoppingAddItem;

  /// No description provided for @shoppingToBuyHeader.
  ///
  /// In en, this message translates to:
  /// **'To buy'**
  String get shoppingToBuyHeader;

  /// No description provided for @shoppingBoughtHeader.
  ///
  /// In en, this message translates to:
  /// **'Bought'**
  String get shoppingBoughtHeader;

  /// No description provided for @shoppingNoItems.
  ///
  /// In en, this message translates to:
  /// **'Nothing on this list yet.'**
  String get shoppingNoItems;

  /// No description provided for @shoppingRemoveItem.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get shoppingRemoveItem;

  /// No description provided for @shoppingDeleteList.
  ///
  /// In en, this message translates to:
  /// **'Delete list'**
  String get shoppingDeleteList;

  /// No description provided for @shoppingDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete this list and everything on it?'**
  String get shoppingDeleteConfirm;

  /// No description provided for @shoppingNotFound.
  ///
  /// In en, this message translates to:
  /// **'This list is no longer available.'**
  String get shoppingNotFound;

  /// No description provided for @shoppingRejectedTitle.
  ///
  /// In en, this message translates to:
  /// **'Some shopping changes could not be saved'**
  String get shoppingRejectedTitle;

  /// No description provided for @shoppingDismiss.
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get shoppingDismiss;

  /// No description provided for @shoppingNeedsSync.
  ///
  /// In en, this message translates to:
  /// **'Sync once so the app knows your household, then try again.'**
  String get shoppingNeedsSync;

  /// No description provided for @shoppingCommandLabel.
  ///
  /// In en, this message translates to:
  /// **'{type, select, createList{New list} addItem{Add item} setPurchased{Bought / not bought} removeItem{Remove item} deleteList{Delete list} purchaseWithExpense{Bought, with an expense} other{Change}}'**
  String shoppingCommandLabel(String type);

  /// No description provided for @receiptScan.
  ///
  /// In en, this message translates to:
  /// **'Scan a receipt'**
  String get receiptScan;

  /// No description provided for @insightsTitle.
  ///
  /// In en, this message translates to:
  /// **'Spending insights'**
  String get insightsTitle;

  /// No description provided for @insightsFindings.
  ///
  /// In en, this message translates to:
  /// **'What stands out'**
  String get insightsFindings;

  /// No description provided for @insightsRecommendations.
  ///
  /// In en, this message translates to:
  /// **'Suggestions'**
  String get insightsRecommendations;

  /// No description provided for @insightsNeedsReview.
  ///
  /// In en, this message translates to:
  /// **'The assistant is not sure about this one, so check the figures yourself.'**
  String get insightsNeedsReview;

  /// No description provided for @substituteTitle.
  ///
  /// In en, this message translates to:
  /// **'Substitutes for {name}'**
  String substituteTitle(String name);

  /// No description provided for @substituteFor.
  ///
  /// In en, this message translates to:
  /// **'Find a substitute'**
  String get substituteFor;

  /// No description provided for @substituteUse.
  ///
  /// In en, this message translates to:
  /// **'Use this'**
  String get substituteUse;

  /// No description provided for @substituteNone.
  ///
  /// In en, this message translates to:
  /// **'No substitutes found.'**
  String get substituteNone;

  /// No description provided for @importTitle.
  ///
  /// In en, this message translates to:
  /// **'Import a recipe'**
  String get importTitle;

  /// No description provided for @importFromText.
  ///
  /// In en, this message translates to:
  /// **'Paste the recipe text'**
  String get importFromText;

  /// No description provided for @importFromUrl.
  ///
  /// In en, this message translates to:
  /// **'Or the address of a web page'**
  String get importFromUrl;

  /// No description provided for @importRead.
  ///
  /// In en, this message translates to:
  /// **'Read the recipe'**
  String get importRead;

  /// No description provided for @importCreate.
  ///
  /// In en, this message translates to:
  /// **'Create this recipe'**
  String get importCreate;

  /// No description provided for @importReview.
  ///
  /// In en, this message translates to:
  /// **'Check this over: the assistant is not sure it read everything correctly.'**
  String get importReview;

  /// No description provided for @importIngredients.
  ///
  /// In en, this message translates to:
  /// **'Ingredients'**
  String get importIngredients;

  /// No description provided for @importSteps.
  ///
  /// In en, this message translates to:
  /// **'Steps'**
  String get importSteps;

  /// No description provided for @importNothing.
  ///
  /// In en, this message translates to:
  /// **'Nothing could be read from that.'**
  String get importNothing;

  /// No description provided for @importAction.
  ///
  /// In en, this message translates to:
  /// **'Import a recipe'**
  String get importAction;

  /// No description provided for @importNeedsSync.
  ///
  /// In en, this message translates to:
  /// **'Sync once so the app knows your household, then try again.'**
  String get importNeedsSync;

  /// No description provided for @aiTools.
  ///
  /// In en, this message translates to:
  /// **'AI tools'**
  String get aiTools;

  /// No description provided for @aiCritique.
  ///
  /// In en, this message translates to:
  /// **'Critique this recipe'**
  String get aiCritique;

  /// No description provided for @aiNutrition.
  ///
  /// In en, this message translates to:
  /// **'Nutrition estimate'**
  String get aiNutrition;

  /// No description provided for @aiScale.
  ///
  /// In en, this message translates to:
  /// **'Scale the servings'**
  String get aiScale;

  /// No description provided for @aiCalories.
  ///
  /// In en, this message translates to:
  /// **'Calories'**
  String get aiCalories;

  /// No description provided for @aiProtein.
  ///
  /// In en, this message translates to:
  /// **'Protein'**
  String get aiProtein;

  /// No description provided for @aiCarbs.
  ///
  /// In en, this message translates to:
  /// **'Carbohydrates'**
  String get aiCarbs;

  /// No description provided for @aiFat.
  ///
  /// In en, this message translates to:
  /// **'Fat'**
  String get aiFat;

  /// No description provided for @aiFiber.
  ///
  /// In en, this message translates to:
  /// **'Fibre'**
  String get aiFiber;

  /// No description provided for @aiServingsFrom.
  ///
  /// In en, this message translates to:
  /// **'Servings now'**
  String get aiServingsFrom;

  /// No description provided for @aiServingsTo.
  ///
  /// In en, this message translates to:
  /// **'Servings wanted'**
  String get aiServingsTo;

  /// No description provided for @aiScaleGo.
  ///
  /// In en, this message translates to:
  /// **'Scale'**
  String get aiScaleGo;

  /// No description provided for @aiScaledFor.
  ///
  /// In en, this message translates to:
  /// **'For {n} servings:'**
  String aiScaledFor(int n);

  /// No description provided for @suggestTitle.
  ///
  /// In en, this message translates to:
  /// **'Suggest a plan'**
  String get suggestTitle;

  /// No description provided for @suggestName.
  ///
  /// In en, this message translates to:
  /// **'Plan name'**
  String get suggestName;

  /// No description provided for @suggestDays.
  ///
  /// In en, this message translates to:
  /// **'Days'**
  String get suggestDays;

  /// No description provided for @suggestStart.
  ///
  /// In en, this message translates to:
  /// **'Starts'**
  String get suggestStart;

  /// No description provided for @suggestMeals.
  ///
  /// In en, this message translates to:
  /// **'Meals'**
  String get suggestMeals;

  /// No description provided for @suggestModeSingle.
  ///
  /// In en, this message translates to:
  /// **'Quick suggestion'**
  String get suggestModeSingle;

  /// No description provided for @suggestModeMulti.
  ///
  /// In en, this message translates to:
  /// **'Several assistants'**
  String get suggestModeMulti;

  /// No description provided for @suggestModeReviewed.
  ///
  /// In en, this message translates to:
  /// **'Reviewed, with checks'**
  String get suggestModeReviewed;

  /// No description provided for @suggestGo.
  ///
  /// In en, this message translates to:
  /// **'Suggest'**
  String get suggestGo;

  /// No description provided for @suggestAccept.
  ///
  /// In en, this message translates to:
  /// **'Create this plan'**
  String get suggestAccept;

  /// No description provided for @suggestApprove.
  ///
  /// In en, this message translates to:
  /// **'Approve and create'**
  String get suggestApprove;

  /// No description provided for @suggestNotes.
  ///
  /// In en, this message translates to:
  /// **'Review notes (only if asked)'**
  String get suggestNotes;

  /// No description provided for @suggestNone.
  ///
  /// In en, this message translates to:
  /// **'No meals were suggested.'**
  String get suggestNone;

  /// No description provided for @suggestChecks.
  ///
  /// In en, this message translates to:
  /// **'Checks'**
  String get suggestChecks;

  /// No description provided for @suggestBlocked.
  ///
  /// In en, this message translates to:
  /// **'The checks stopped this plan: {reason}'**
  String suggestBlocked(String reason);

  /// No description provided for @suggestNeedsHousehold.
  ///
  /// In en, this message translates to:
  /// **'Sync once so the app knows your household, then try again.'**
  String get suggestNeedsHousehold;

  /// No description provided for @suggestUnknownRecipe.
  ///
  /// In en, this message translates to:
  /// **'A recipe you don\'t have yet'**
  String get suggestUnknownRecipe;

  /// No description provided for @shoppingFill.
  ///
  /// In en, this message translates to:
  /// **'Add from a recipe or plan'**
  String get shoppingFill;

  /// No description provided for @shoppingFillRecipe.
  ///
  /// In en, this message translates to:
  /// **'Recipe'**
  String get shoppingFillRecipe;

  /// No description provided for @shoppingFillPlan.
  ///
  /// In en, this message translates to:
  /// **'Meal plan'**
  String get shoppingFillPlan;

  /// No description provided for @shoppingFillGo.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get shoppingFillGo;

  /// No description provided for @shoppingFillDone.
  ///
  /// In en, this message translates to:
  /// **'Added to the list.'**
  String get shoppingFillDone;

  /// No description provided for @planNew.
  ///
  /// In en, this message translates to:
  /// **'New plan'**
  String get planNew;

  /// No description provided for @planNewName.
  ///
  /// In en, this message translates to:
  /// **'Plan name'**
  String get planNewName;

  /// No description provided for @planNewCreate.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get planNewCreate;

  /// No description provided for @planNeedsHousehold.
  ///
  /// In en, this message translates to:
  /// **'Sync once so the app knows your household, then try again.'**
  String get planNeedsHousehold;

  /// No description provided for @peopleNewHousehold.
  ///
  /// In en, this message translates to:
  /// **'New household'**
  String get peopleNewHousehold;

  /// No description provided for @peopleHouseholdName.
  ///
  /// In en, this message translates to:
  /// **'Household name'**
  String get peopleHouseholdName;

  /// No description provided for @peopleAddPerson.
  ///
  /// In en, this message translates to:
  /// **'Add person'**
  String get peopleAddPerson;

  /// No description provided for @peopleAddExisting.
  ///
  /// In en, this message translates to:
  /// **'Add someone from another household'**
  String get peopleAddExisting;

  /// No description provided for @peopleNoOthers.
  ///
  /// In en, this message translates to:
  /// **'Everyone is already in this household.'**
  String get peopleNoOthers;

  /// No description provided for @peopleName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get peopleName;

  /// No description provided for @peopleGender.
  ///
  /// In en, this message translates to:
  /// **'Gender'**
  String get peopleGender;

  /// No description provided for @peopleDeleteHousehold.
  ///
  /// In en, this message translates to:
  /// **'Delete household'**
  String get peopleDeleteHousehold;

  /// No description provided for @peopleDeleteHouseholdConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete this household? Its meal plans, shopping lists and people will no longer be reachable.'**
  String get peopleDeleteHouseholdConfirm;

  /// No description provided for @peopleDeletePerson.
  ///
  /// In en, this message translates to:
  /// **'Delete person'**
  String get peopleDeletePerson;

  /// No description provided for @peopleDeletePersonConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete this person?'**
  String get peopleDeletePersonConfirm;

  /// No description provided for @peopleDone.
  ///
  /// In en, this message translates to:
  /// **'Saved.'**
  String get peopleDone;

  /// No description provided for @enumsGender.
  ///
  /// In en, this message translates to:
  /// **'{value, select, v1{Male} v2{Female} v3{Other} other{Other}}'**
  String enumsGender(String value);

  /// No description provided for @planEditPeople.
  ///
  /// In en, this message translates to:
  /// **'Edit portions and notes'**
  String get planEditPeople;

  /// No description provided for @planWhose.
  ///
  /// In en, this message translates to:
  /// **'Whose meal?'**
  String get planWhose;

  /// No description provided for @planAssignedRecipe.
  ///
  /// In en, this message translates to:
  /// **'Recipe'**
  String get planAssignedRecipe;

  /// No description provided for @planPortion.
  ///
  /// In en, this message translates to:
  /// **'Portion multiplier'**
  String get planPortion;

  /// No description provided for @planNotes.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get planNotes;

  /// No description provided for @suggestSource.
  ///
  /// In en, this message translates to:
  /// **'Recipe source'**
  String get suggestSource;

  /// No description provided for @suggestSourceAll.
  ///
  /// In en, this message translates to:
  /// **'All recipes'**
  String get suggestSourceAll;

  /// No description provided for @suggestSourceManual.
  ///
  /// In en, this message translates to:
  /// **'Created by hand only'**
  String get suggestSourceManual;

  /// No description provided for @suggestSourceImported.
  ///
  /// In en, this message translates to:
  /// **'Imported only'**
  String get suggestSourceImported;

  /// No description provided for @suggestOrigin.
  ///
  /// In en, this message translates to:
  /// **'Recipe kind'**
  String get suggestOrigin;

  /// No description provided for @suggestOriginAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get suggestOriginAll;

  /// No description provided for @suggestPriority.
  ///
  /// In en, this message translates to:
  /// **'Ingredients to use up'**
  String get suggestPriority;

  /// No description provided for @suggestPriorityHint.
  ///
  /// In en, this message translates to:
  /// **'Recipes that use these are preferred.'**
  String get suggestPriorityHint;

  /// No description provided for @suggestWho.
  ///
  /// In en, this message translates to:
  /// **'Who eats: {meal}'**
  String suggestWho(String meal);

  /// No description provided for @statsTitle.
  ///
  /// In en, this message translates to:
  /// **'Cooking stats'**
  String get statsTitle;

  /// No description provided for @statsDescription.
  ///
  /// In en, this message translates to:
  /// **'How often you cooked each recipe.'**
  String get statsDescription;

  /// No description provided for @statsEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing cooked yet. Tap \"I cooked this\" on a recipe.'**
  String get statsEmpty;

  /// No description provided for @statsLastCooked.
  ///
  /// In en, this message translates to:
  /// **'Last cooked'**
  String get statsLastCooked;

  /// No description provided for @statsTimes.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 time} other{{count} times}}'**
  String statsTimes(int count);

  /// No description provided for @unitsTitle.
  ///
  /// In en, this message translates to:
  /// **'Measurement units'**
  String get unitsTitle;

  /// No description provided for @unitsAdd.
  ///
  /// In en, this message translates to:
  /// **'Add a unit'**
  String get unitsAdd;

  /// No description provided for @unitsName.
  ///
  /// In en, this message translates to:
  /// **'Name, e.g. gram'**
  String get unitsName;

  /// No description provided for @unitsAbbreviation.
  ///
  /// In en, this message translates to:
  /// **'Short, e.g. g'**
  String get unitsAbbreviation;

  /// No description provided for @unitsAddAction.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get unitsAddAction;

  /// No description provided for @unitsDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get unitsDelete;

  /// No description provided for @unitsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No units yet.'**
  String get unitsEmpty;

  /// No description provided for @unitsConfirmDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete the unit \"{name}\"?'**
  String unitsConfirmDelete(String name);

  /// No description provided for @settingsTheme.
  ///
  /// In en, this message translates to:
  /// **'Colour theme'**
  String get settingsTheme;

  /// No description provided for @settingsThemeName.
  ///
  /// In en, this message translates to:
  /// **'{id, select, warm{Warm & Earthy} fresh{Fresh & Green} indigo{Indigo Modern} other{{id}}}'**
  String settingsThemeName(String id);

  /// No description provided for @cookedBy.
  ///
  /// In en, this message translates to:
  /// **'Cooked by'**
  String get cookedBy;

  /// No description provided for @historyBy.
  ///
  /// In en, this message translates to:
  /// **'By {names}'**
  String historyBy(String names);

  /// No description provided for @settingsClearData.
  ///
  /// In en, this message translates to:
  /// **'Clear all my data'**
  String get settingsClearData;

  /// No description provided for @settingsClearDataAction.
  ///
  /// In en, this message translates to:
  /// **'Delete everything'**
  String get settingsClearDataAction;

  /// No description provided for @settingsClearDataWarning.
  ///
  /// In en, this message translates to:
  /// **'This will permanently delete all your recipes, people, households, meal plans, shopping lists and expenses. This cannot be undone. Are you sure?'**
  String get settingsClearDataWarning;

  /// No description provided for @settingsClearDataDone.
  ///
  /// In en, this message translates to:
  /// **'All your data was deleted.'**
  String get settingsClearDataDone;

  /// No description provided for @filterTitle.
  ///
  /// In en, this message translates to:
  /// **'Filters'**
  String get filterTitle;

  /// No description provided for @filterType.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get filterType;

  /// No description provided for @filterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get filterAll;

  /// No description provided for @filterSource.
  ///
  /// In en, this message translates to:
  /// **'Source'**
  String get filterSource;

  /// No description provided for @filterSourceManual.
  ///
  /// In en, this message translates to:
  /// **'Created by hand'**
  String get filterSourceManual;

  /// No description provided for @filterSourceImported.
  ///
  /// In en, this message translates to:
  /// **'Imported'**
  String get filterSourceImported;

  /// No description provided for @filterOrigin.
  ///
  /// In en, this message translates to:
  /// **'Kind'**
  String get filterOrigin;

  /// No description provided for @filterStars.
  ///
  /// In en, this message translates to:
  /// **'Rating'**
  String get filterStars;

  /// No description provided for @filterStarsUp.
  ///
  /// In en, this message translates to:
  /// **'{n} stars and up'**
  String filterStarsUp(int n);

  /// No description provided for @filterApply.
  ///
  /// In en, this message translates to:
  /// **'Show'**
  String get filterApply;

  /// No description provided for @filterClear.
  ///
  /// In en, this message translates to:
  /// **'Clear filters'**
  String get filterClear;

  /// No description provided for @cookTimer.
  ///
  /// In en, this message translates to:
  /// **'Timer'**
  String get cookTimer;

  /// No description provided for @cookTimerStart.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get cookTimerStart;

  /// No description provided for @cookTimerCustom.
  ///
  /// In en, this message translates to:
  /// **'Minutes'**
  String get cookTimerCustom;

  /// No description provided for @cookTimerMinutes.
  ///
  /// In en, this message translates to:
  /// **'{n} min'**
  String cookTimerMinutes(int n);

  /// No description provided for @cookTimerSeconds.
  ///
  /// In en, this message translates to:
  /// **'{n} s'**
  String cookTimerSeconds(int n);

  /// No description provided for @cookTimerHint.
  ///
  /// In en, this message translates to:
  /// **'Start {label} timer'**
  String cookTimerHint(String label);

  /// No description provided for @cookTimerDone.
  ///
  /// In en, this message translates to:
  /// **'Timer finished: {label}'**
  String cookTimerDone(String label);

  /// No description provided for @cookTimerLeave.
  ///
  /// In en, this message translates to:
  /// **'A timer is still running. If you leave now it stops.'**
  String get cookTimerLeave;

  /// No description provided for @cookTimerLeaveAction.
  ///
  /// In en, this message translates to:
  /// **'Leave'**
  String get cookTimerLeaveAction;

  /// No description provided for @homeToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get homeToday;

  /// No description provided for @homeCook.
  ///
  /// In en, this message translates to:
  /// **'Cook'**
  String get homeCook;

  /// No description provided for @homeShopping.
  ///
  /// In en, this message translates to:
  /// **'Shopping'**
  String get homeShopping;

  /// No description provided for @settingsBrightness.
  ///
  /// In en, this message translates to:
  /// **'Light or dark'**
  String get settingsBrightness;

  /// No description provided for @settingsBrightnessSystem.
  ///
  /// In en, this message translates to:
  /// **'Phone'**
  String get settingsBrightnessSystem;

  /// No description provided for @settingsBrightnessLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get settingsBrightnessLight;

  /// No description provided for @settingsBrightnessDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get settingsBrightnessDark;

  /// No description provided for @homePeople.
  ///
  /// In en, this message translates to:
  /// **'People'**
  String get homePeople;

  /// No description provided for @homeStats.
  ///
  /// In en, this message translates to:
  /// **'Statistics'**
  String get homeStats;

  /// No description provided for @homePickRecipe.
  ///
  /// In en, this message translates to:
  /// **'Pick a recipe'**
  String get homePickRecipe;

  /// No description provided for @statsTabOverview.
  ///
  /// In en, this message translates to:
  /// **'Overview'**
  String get statsTabOverview;

  /// No description provided for @statsTabRanking.
  ///
  /// In en, this message translates to:
  /// **'Ranking'**
  String get statsTabRanking;

  /// No description provided for @statsTabCalendar.
  ///
  /// In en, this message translates to:
  /// **'Calendar'**
  String get statsTabCalendar;

  /// No description provided for @statsTabBreakdown.
  ///
  /// In en, this message translates to:
  /// **'Breakdown'**
  String get statsTabBreakdown;

  /// No description provided for @statsPeriodWeek.
  ///
  /// In en, this message translates to:
  /// **'Week'**
  String get statsPeriodWeek;

  /// No description provided for @statsPeriodMonth.
  ///
  /// In en, this message translates to:
  /// **'Month'**
  String get statsPeriodMonth;

  /// No description provided for @statsPeriodYear.
  ///
  /// In en, this message translates to:
  /// **'Year'**
  String get statsPeriodYear;

  /// No description provided for @statsPeriodAll.
  ///
  /// In en, this message translates to:
  /// **'All time'**
  String get statsPeriodAll;

  /// No description provided for @statsPeriodPrevious.
  ///
  /// In en, this message translates to:
  /// **'Earlier'**
  String get statsPeriodPrevious;

  /// No description provided for @statsPeriodNext.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get statsPeriodNext;

  /// No description provided for @statsKpiTimes.
  ///
  /// In en, this message translates to:
  /// **'times cooked'**
  String get statsKpiTimes;

  /// No description provided for @statsKpiRecipes.
  ///
  /// In en, this message translates to:
  /// **'different recipes'**
  String get statsKpiRecipes;

  /// No description provided for @statsKpiServings.
  ///
  /// In en, this message translates to:
  /// **'servings'**
  String get statsKpiServings;

  /// No description provided for @statsKpiStreak.
  ///
  /// In en, this message translates to:
  /// **'longest streak'**
  String get statsKpiStreak;

  /// No description provided for @statsDays.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day} other{{count} days}}'**
  String statsDays(int count);

  /// No description provided for @statsStreakNow.
  ///
  /// In en, this message translates to:
  /// **'now: {days}'**
  String statsStreakNow(String days);

  /// No description provided for @statsMore.
  ///
  /// In en, this message translates to:
  /// **'{count} more than before'**
  String statsMore(int count);

  /// No description provided for @statsLess.
  ///
  /// In en, this message translates to:
  /// **'{count} fewer than before'**
  String statsLess(int count);

  /// No description provided for @statsSame.
  ///
  /// In en, this message translates to:
  /// **'same as before'**
  String get statsSame;

  /// No description provided for @statsByDay.
  ///
  /// In en, this message translates to:
  /// **'BY DAY'**
  String get statsByDay;

  /// No description provided for @statsByWeek.
  ///
  /// In en, this message translates to:
  /// **'BY WEEK'**
  String get statsByWeek;

  /// No description provided for @statsByMonth.
  ///
  /// In en, this message translates to:
  /// **'BY MONTH'**
  String get statsByMonth;

  /// No description provided for @statsByYear.
  ///
  /// In en, this message translates to:
  /// **'BY YEAR'**
  String get statsByYear;

  /// No description provided for @statsMostCooked.
  ///
  /// In en, this message translates to:
  /// **'MOST COOKED'**
  String get statsMostCooked;

  /// No description provided for @statsForgottenNudge.
  ///
  /// In en, this message translates to:
  /// **'{name} has not been cooked for {days}.'**
  String statsForgottenNudge(String name, String days);

  /// No description provided for @statsOpenRecipe.
  ///
  /// In en, this message translates to:
  /// **'Open recipe'**
  String get statsOpenRecipe;

  /// No description provided for @statsSortMost.
  ///
  /// In en, this message translates to:
  /// **'Most cooked'**
  String get statsSortMost;

  /// No description provided for @statsSortForgotten.
  ///
  /// In en, this message translates to:
  /// **'Forgotten'**
  String get statsSortForgotten;

  /// No description provided for @statsSortNew.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get statsSortNew;

  /// No description provided for @statsSortBest.
  ///
  /// In en, this message translates to:
  /// **'Best rated'**
  String get statsSortBest;

  /// No description provided for @statsFilterType.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get statsFilterType;

  /// No description provided for @statsFilterOrigin.
  ///
  /// In en, this message translates to:
  /// **'Cuisine'**
  String get statsFilterOrigin;

  /// No description provided for @statsFilterCook.
  ///
  /// In en, this message translates to:
  /// **'Who'**
  String get statsFilterCook;

  /// No description provided for @statsFilterAny.
  ///
  /// In en, this message translates to:
  /// **'all'**
  String get statsFilterAny;

  /// No description provided for @statsFilterClear.
  ///
  /// In en, this message translates to:
  /// **'Clear filters'**
  String get statsFilterClear;

  /// No description provided for @statsLastOn.
  ///
  /// In en, this message translates to:
  /// **'last {date}'**
  String statsLastOn(String date);

  /// No description provided for @statsFirstOn.
  ///
  /// In en, this message translates to:
  /// **'first {date}'**
  String statsFirstOn(String date);

  /// No description provided for @statsNothingInPeriod.
  ///
  /// In en, this message translates to:
  /// **'Nothing cooked in this period.'**
  String get statsNothingInPeriod;

  /// No description provided for @statsNothingMatches.
  ///
  /// In en, this message translates to:
  /// **'Nothing matches these filters.'**
  String get statsNothingMatches;

  /// No description provided for @statsDaysWithCooking.
  ///
  /// In en, this message translates to:
  /// **'{cooked} of {total} days with cooking'**
  String statsDaysWithCooking(int cooked, int total);

  /// No description provided for @statsStreakChip.
  ///
  /// In en, this message translates to:
  /// **'streak: {days}'**
  String statsStreakChip(String days);

  /// No description provided for @statsPickDay.
  ///
  /// In en, this message translates to:
  /// **'Tap a day to see what was cooked.'**
  String get statsPickDay;

  /// No description provided for @statsServings.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 serving} other{{count} servings}}'**
  String statsServings(int count);

  /// No description provided for @statsCookedBy.
  ///
  /// In en, this message translates to:
  /// **'cooked by {names}'**
  String statsCookedBy(String names);

  /// No description provided for @statsByType.
  ///
  /// In en, this message translates to:
  /// **'BY DISH TYPE'**
  String get statsByType;

  /// No description provided for @statsByCook.
  ///
  /// In en, this message translates to:
  /// **'WHO COOKS'**
  String get statsByCook;

  /// No description provided for @statsByWeekday.
  ///
  /// In en, this message translates to:
  /// **'BY WEEKDAY'**
  String get statsByWeekday;

  /// No description provided for @statsByOrigin.
  ///
  /// In en, this message translates to:
  /// **'CUISINE'**
  String get statsByOrigin;

  /// No description provided for @statsUnknown.
  ///
  /// In en, this message translates to:
  /// **'Not recorded'**
  String get statsUnknown;

  /// No description provided for @statsTimesShort.
  ///
  /// In en, this message translates to:
  /// **'times'**
  String get statsTimesShort;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['bg', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'bg':
      return AppLocalizationsBg();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}

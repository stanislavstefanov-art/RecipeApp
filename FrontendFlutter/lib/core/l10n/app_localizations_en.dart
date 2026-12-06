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
}

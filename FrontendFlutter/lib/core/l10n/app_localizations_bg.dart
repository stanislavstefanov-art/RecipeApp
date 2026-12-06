// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Bulgarian (`bg`).
class AppLocalizationsBg extends AppLocalizations {
  AppLocalizationsBg([String locale = 'bg']) : super(locale);

  @override
  String get appTitle => 'Рецепти';

  @override
  String get navRecipes => 'Рецепти';

  @override
  String get navSettings => 'Настройки';

  @override
  String get commonLoading => 'Зареждане…';

  @override
  String get commonError => 'Грешка';

  @override
  String get commonRetry => 'Опитай отново';

  @override
  String get authSignIn => 'Вход';

  @override
  String get authSignUp => 'Регистрация';

  @override
  String get authEmail => 'Имейл';

  @override
  String get authPassword => 'Парола';

  @override
  String get authDisplayName => 'Показвано име';

  @override
  String get authNoAccount => 'Нямате акаунт?';

  @override
  String get authHaveAccount => 'Вече имате акаунт?';

  @override
  String get authWelcomeBack => 'Добре дошли отново';

  @override
  String get authWelcome => 'Създайте своя акаунт';

  @override
  String get authLogout => 'Изход';

  @override
  String get validationRequired => 'Полето е задължително.';

  @override
  String get validationEmail => 'Моля, въведете валиден имейл адрес.';

  @override
  String validationMinLength(int min) {
    return 'Минималната дължина е $min знака.';
  }

  @override
  String validationMaxLength(int max) {
    return 'Максималната дължина е $max знака.';
  }

  @override
  String get validationPasswordLetter =>
      'Паролата трябва да съдържа поне една буква.';

  @override
  String get validationPasswordDigit =>
      'Паролата трябва да съдържа поне една цифра.';

  @override
  String get recipesTitle => 'Рецепти';

  @override
  String get recipesNoRecipes => 'Все още няма рецепти.';

  @override
  String get recipesNoRecipesDesc =>
      'Рецептите, добавени в уеб приложението, се появяват тук след синхронизация.';

  @override
  String get recipesNoMatches => 'Няма рецепти, отговарящи на търсенето.';

  @override
  String get recipesSearchHint => 'Търсене по име или съставка';

  @override
  String get recipesIngredients => 'Съставки';

  @override
  String get recipesSteps => 'Стъпки';

  @override
  String get recipesNoIngredients => 'Все още няма добавени съставки.';

  @override
  String get recipesNoSteps => 'Все още няма добавени стъпки.';

  @override
  String get recipesSeasonality => 'Сезонност';

  @override
  String get recipesType => 'Вид';

  @override
  String get recipesOrigin => 'Произход';

  @override
  String get recipesDifficulty => 'Трудност';

  @override
  String get recipesMealsPerCook => 'Хранения от едно готвене';

  @override
  String get recipesAppropriateFor => 'Подходяща за';

  @override
  String get recipesNotFound => 'Тази рецепта вече не е налична.';

  @override
  String get ratingsTitle => 'Оценки';

  @override
  String get ratingsYourRating => 'Вашата оценка';

  @override
  String get ratingsNoRatings => 'Няма оценки все още.';

  @override
  String ratingsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count оценки',
      one: '1 оценка',
      zero: 'Няма оценки',
    );
    return '$_temp0';
  }

  @override
  String enumsMealType(String value) {
    String _temp0 = intl.Intl.selectLogic(value, {
      'v1': 'Закуска',
      'v2': 'Обяд',
      'v3': 'Вечеря',
      'v4': 'Междинно хранене',
      'other': '—',
    });
    return '$_temp0';
  }

  @override
  String enumsSeason(String value) {
    String _temp0 = intl.Intl.selectLogic(value, {
      'v0': 'Целогодишно',
      'v1': 'Пролет',
      'v2': 'Лято',
      'v3': 'Есен',
      'v4': 'Зима',
      'other': '—',
    });
    return '$_temp0';
  }

  @override
  String enumsRecipeType(String value) {
    String _temp0 = intl.Intl.selectLogic(value, {
      'v1': 'Основно ястие',
      'v2': 'Салата',
      'v3': 'Предястие',
      'other': '—',
    });
    return '$_temp0';
  }

  @override
  String enumsRecipeOrigin(String value) {
    String _temp0 = intl.Intl.selectLogic(value, {
      'v1': 'Домашна',
      'v2': 'Заимствана',
      'v3': 'Купена',
      'other': '—',
    });
    return '$_temp0';
  }

  @override
  String enumsDifficulty(String value) {
    String _temp0 = intl.Intl.selectLogic(value, {
      'v1': 'Лесна',
      'v2': 'Средна',
      'v3': 'Трудна',
      'other': '—',
    });
    return '$_temp0';
  }

  @override
  String get errorsRecipeNotFound => 'Рецептата не е намерена.';

  @override
  String get errorsAuthRequired => 'Моля, влезте, за да продължите.';

  @override
  String get errorsInvalidCredentials => 'Грешен имейл или парола.';

  @override
  String get errorsEmailExists => 'Вече съществува акаунт с този имейл.';

  @override
  String get errorsAuthProviderMismatch =>
      'Този имейл е регистриран с парола — влезте по този начин.';

  @override
  String get errorsSessionExpired => 'Сесията ви изтече. Моля, влезте отново.';

  @override
  String get errorsNotAMember => 'Нямате достъп до това домакинство.';

  @override
  String get errorsNetwork =>
      'Няма връзка със сървъра. Проверете интернет връзката.';

  @override
  String get errorsServerWaking =>
      'Сървърът се стартира. Опитайте отново след минута.';

  @override
  String get errorsUnknown => 'Нещо се обърка.';

  @override
  String get settingsTitle => 'Настройки';

  @override
  String get settingsLanguage => 'Език';

  @override
  String get settingsLanguageBg => 'Български';

  @override
  String get settingsLanguageEn => 'English';

  @override
  String get settingsPullInterval => 'Проверявай за промени на всеки';

  @override
  String settingsHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count часа',
      one: '1 час',
    );
    return '$_temp0';
  }

  @override
  String get settingsSync => 'Синхронизация';

  @override
  String get settingsSyncNow => 'Синхронизирай сега';

  @override
  String get syncNever => 'Все още няма синхронизация';

  @override
  String get syncRunning => 'Синхронизиране…';

  @override
  String get syncFailed => 'Синхронизацията не успя — ще опитаме пак по-късно';

  @override
  String get syncSignInNeeded => 'Влезте отново, за да синхронизирате';

  @override
  String get syncSignInAction => 'Вход';

  @override
  String syncMinutesAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Синхронизирано преди $count мин',
      one: 'Синхронизирано преди 1 мин',
      zero: 'Синхронизирано току-що',
    );
    return '$_temp0';
  }

  @override
  String syncHoursAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Синхронизирано преди $count ч',
      one: 'Синхронизирано преди 1 ч',
    );
    return '$_temp0';
  }

  @override
  String syncDaysAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Синхронизирано преди $count дни',
      one: 'Синхронизирано преди 1 ден',
    );
    return '$_temp0';
  }
}

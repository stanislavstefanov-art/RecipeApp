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

  @override
  String get commonSave => 'Запази';

  @override
  String get commonCancel => 'Отказ';

  @override
  String get commonNotSet => 'Не е зададено';

  @override
  String get newRecipeTitle => 'Нова рецепта';

  @override
  String get newRecipeName => 'Име на рецептата';

  @override
  String get newRecipeCreate => 'Създай';

  @override
  String get newRecipeNeedsSync =>
      'Синхронизирайте веднъж, за да научи приложението вашето домакинство, и опитайте пак.';

  @override
  String get editRename => 'Преименувай';

  @override
  String get editAddIngredient => 'Добави съставка';

  @override
  String get editEditIngredient => 'Промени съставка';

  @override
  String get editIngredientName => 'Име';

  @override
  String get editQuantity => 'Количество';

  @override
  String get editUnit => 'Мерна единица';

  @override
  String get editAddStep => 'Добави стъпка';

  @override
  String get editEditStep => 'Промени стъпка';

  @override
  String get editInstruction => 'Инструкция';

  @override
  String get editDeleteRecipe => 'Изтрий рецептата';

  @override
  String get editDeleteRecipeConfirm =>
      'Да изтрия ли тази рецепта с всичко в нея?';

  @override
  String get editRemove => 'Премахни';

  @override
  String get expensesTitle => 'Разходи';

  @override
  String get expensesTotal => 'Общо';

  @override
  String get expensesNone => 'Няма разходи този месец.';

  @override
  String get expensesRejectedTitle =>
      'Някои разходи не можаха да бъдат запазени';

  @override
  String get expenseAdd => 'Добави разход';

  @override
  String get expenseAmount => 'Сума';

  @override
  String get expenseCategory => 'Категория';

  @override
  String get expenseDescription => 'Бележка (по желание)';

  @override
  String get expenseHousehold => 'Домакинство';

  @override
  String get expenseNeedsHousehold =>
      'Синхронизирайте веднъж, за да разпознае приложението домакинството ви, и опитайте пак.';

  @override
  String get shoppingBoughtWithExpense => 'Купено, с разход';

  @override
  String enumsExpenseCategory(String value) {
    String _temp0 = intl.Intl.selectLogic(value, {
      'v1': 'Храна',
      'v2': 'Транспорт',
      'v3': 'Жилище',
      'v4': 'Сметки',
      'v5': 'Развлечения',
      'v6': 'Здраве',
      'v7': 'Друго',
      'other': 'Друго',
    });
    return '$_temp0';
  }

  @override
  String get plansTitle => 'Менюта';

  @override
  String get plansEmpty => 'Още няма менюта';

  @override
  String get plansEmptyDesc =>
      'Натиснете +, за да направите меню, или го направете в уеб приложението: всички се показват тук и могат да се гледат без връзка.';

  @override
  String plansMeals(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count хранения',
      one: '1 хранене',
    );
    return '$_temp0';
  }

  @override
  String get planNoMeals => 'Още няма планирани хранения.';

  @override
  String get planToday => 'Днес';

  @override
  String get planUnknownRecipe => 'Рецепта, която вече не е налична';

  @override
  String get planSwap => 'Размени с друго хранене';

  @override
  String get planSwapWith => 'Размени с';

  @override
  String get planRemoveMeal => 'Махни от менюто';

  @override
  String get planDelete => 'Изтрий менюто';

  @override
  String get planAddMeal => 'Добави хранене';

  @override
  String get planMealRecipe => 'Рецепта';

  @override
  String get planMealType => 'Хранене';

  @override
  String get planMealWho => 'Кой го яде';

  @override
  String get planNoPeople =>
      'Още не са известни хора за това домакинство. Синхронизирайте веднъж или ги добавете в уеб приложението.';

  @override
  String get planMealTaken => 'Някой вече има хранене в това време.';

  @override
  String get peopleTitle => 'Хора и домакинства';

  @override
  String get peopleEmpty => 'Още няма домакинства';

  @override
  String get peopleEmptyDesc =>
      'Създайте първото си домакинство с бутона +, или дръпнете надолу, за да синхронизирате.';

  @override
  String get peopleNoOne => 'Още няма никой в това домакинство.';

  @override
  String get peopleDiet => 'Хранене';

  @override
  String get peopleHealth => 'Здраве';

  @override
  String get peopleBorn => 'Роден(а)';

  @override
  String get peopleNotes => 'Бележки';

  @override
  String get peopleNoDetails => 'Няма подробности.';

  @override
  String get commonClose => 'Затвори';

  @override
  String enumsDietaryPreference(String value) {
    String _temp0 = intl.Intl.selectLogic(value, {
      'v1': 'Вегетарианско',
      'v2': 'Песко-вегетарианско',
      'v3': 'Веган',
      'v4': 'Високо съдържание на протеин',
      'other': 'Друго',
    });
    return '$_temp0';
  }

  @override
  String enumsHealthConcern(String value) {
    String _temp0 = intl.Intl.selectLogic(value, {
      'v1': 'Диабет',
      'v2': 'Високо кръвно',
      'v3': 'Непоносимост към глутен',
      'other': 'Друго',
    });
    return '$_temp0';
  }

  @override
  String get planDeleteConfirm => 'Да изтрия ли това меню?';

  @override
  String get planNotFound => 'Това меню вече не е налично.';

  @override
  String get plansRejectedTitle =>
      'Някои промени в менюто не можаха да бъдат запазени';

  @override
  String planCommandLabel(String type) {
    String _temp0 = intl.Intl.selectLogic(type, {
      'removeEntry': 'Махане на хранене',
      'swapEntries': 'Размяна на хранения',
      'deletePlan': 'Изтриване на меню',
      'addEntry': 'Добавяне на хранене',
      'createPlan': 'Създаване на план',
      'updateAssignment': 'Промяна на порции',
      'other': 'Промяна',
    });
    return '$_temp0';
  }

  @override
  String get cookedTitle => 'Сготвих това';

  @override
  String get cookedServings => 'Порции';

  @override
  String get cookedNotes => 'Бележки (по желание)';

  @override
  String get cookedLog => 'Запиши';

  @override
  String get cookedNotNow => 'Не сега';

  @override
  String get cookedLogged => 'Добавено в историята на готвенето';

  @override
  String get historyTitle => 'История на готвенето';

  @override
  String get historyEmpty => 'Още не е готвено.';

  @override
  String historyServings(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count порции',
      one: '1 порция',
    );
    return '$_temp0';
  }

  @override
  String get historyWaiting => 'Чака синхронизиране';

  @override
  String get historyRefused => 'Не можа да бъде запазено';

  @override
  String get settingsData => 'Вашите данни';

  @override
  String get exportTitle => 'Експорт към LifeStyleBuddy';

  @override
  String get exportHint =>
      'Историята на готвенето ви като файл за внасяне в LifeStyleBuddy. Ако внесете същия файл два пъти, ще се брои два пъти.';

  @override
  String get exportEmpty => 'Още няма какво да се експортира.';

  @override
  String get exportNeedsConnection =>
      'Експортът изисква връзка. Опитайте пак, когато сте онлайн.';

  @override
  String get imageAdd => 'Добави снимка';

  @override
  String get imageChange => 'Смени снимката';

  @override
  String get imageRemove => 'Премахни снимката';

  @override
  String get imageCamera => 'Направи снимка';

  @override
  String get imageGallery => 'Избери от галерията';

  @override
  String get imageNeedsConnection =>
      'Снимките изискват връзка. Опитайте пак, когато сте онлайн.';

  @override
  String get imageSyncFirst =>
      'Първо синхронизирайте тази рецепта, после добавете снимка.';

  @override
  String get editDeleteMyRating => 'Премахни моята оценка';

  @override
  String get editMoveUp => 'Премести нагоре';

  @override
  String get editMoveDown => 'Премести надолу';

  @override
  String get editRate => 'Докоснете звезда, за да оцените';

  @override
  String get validationNumber => 'Въведете число, по-голямо от нула.';

  @override
  String syncChangesWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count промени чакат синхронизация',
      one: '1 промяна чака синхронизация',
    );
    return '$_temp0';
  }

  @override
  String syncNeedsAttention(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count промени изискват вашето внимание',
      one: '1 промяна изисква вашето внимание',
    );
    return '$_temp0';
  }

  @override
  String get syncReview => 'Прегледай';

  @override
  String get recipeWaiting => 'Чака синхронизация';

  @override
  String get recipeNeedsAttention => 'Изисква внимание';

  @override
  String get conflictsTitle => 'Промени, които изискват внимание';

  @override
  String get conflictsEmpty => 'Нищо не изисква вашето внимание.';

  @override
  String conflictsRecipe(String name) {
    return 'Рецепта: $name';
  }

  @override
  String get conflictsYourChange => 'Вашата промяна';

  @override
  String get conflictsServerNow => 'На сървъра сега';

  @override
  String get conflictsKeepMine => 'Запази моята';

  @override
  String get conflictsKeepServer => 'Запази сървърната';

  @override
  String get conflictsDiscard => 'Отхвърли';

  @override
  String get conflictsNeedsConnection =>
      'Свържете се с интернет, за да разрешите това.';

  @override
  String get conflictKindConflict => 'Някой друг също е променил това';

  @override
  String get conflictKindRejected => 'Сървърът не прие това';

  @override
  String get conflictKindStale => 'Непотвърдено повече от 30 дни';

  @override
  String commandLabel(String type) {
    String _temp0 = intl.Intl.selectLogic(type, {
      'createRecipe': 'Нова рецепта',
      'rename': 'Преименуване',
      'setType': 'Вид',
      'setOrigin': 'Произход',
      'setDifficulty': 'Трудност',
      'setMealsPerCook': 'Хранения от едно готвене',
      'setSeasonality': 'Сезонност',
      'setSuitableMealTypes': 'Подходяща за',
      'addIngredient': 'Добавяне на съставка',
      'updateIngredient': 'Промяна на съставка',
      'addStep': 'Добавяне на стъпка',
      'updateStep': 'Промяна на стъпка',
      'moveStep': 'Преместване на стъпка',
      'rate': 'Оценка',
      'deleteRecipe': 'Изтриване на рецепта',
      'removeIngredient': 'Премахване на съставка',
      'removeStep': 'Премахване на стъпка',
      'deleteRating': 'Премахване на моята оценка',
      'other': 'Промяна',
    });
    return '$_temp0';
  }

  @override
  String get voiceListening => 'Слушам…';

  @override
  String get voiceUnavailable => 'Гласовото въвеждане не е налично в момента.';

  @override
  String get voiceReadFailed => 'Не успях да прочета това на глас.';

  @override
  String get voiceNotUnderstood => 'Съжалявам, не разбрах тази команда';

  @override
  String get voiceDictate => 'Диктувай';

  @override
  String get cookStart => 'Готви';

  @override
  String cookStepOf(int n, int total) {
    return 'Стъпка $n от $total';
  }

  @override
  String get cookBack => 'Назад';

  @override
  String get cookNext => 'Напред';

  @override
  String get cookFinish => 'Готово';

  @override
  String get cookNoSteps => 'Тази рецепта още няма стъпки.';

  @override
  String get cookReadAloud => 'Прочети стъпката на глас';

  @override
  String get cookStopReading => 'Спри четенето';

  @override
  String get cookVoiceCommand => 'Гласова команда';

  @override
  String get settingsCooking => 'Режим на готвене';

  @override
  String get settingsCookingReadAloud => 'Чети всяка стъпка на глас';

  @override
  String get settingsCookingReadAloudHint =>
      'По подразбиране е изключено: режимът на готвене мълчи, освен ако не докоснете високоговорителя или не кажете „повтори“.';

  @override
  String get shoppingTitle => 'Списъци за пазаруване';

  @override
  String get shoppingNoLists => 'Още няма списъци за пазаруване';

  @override
  String get shoppingNoListsDesc =>
      'Докоснете +, за да започнете. Работи без връзка и се синхронизира по-късно.';

  @override
  String get shoppingNewList => 'Нов списък';

  @override
  String get shoppingListName => 'Име на списъка';

  @override
  String shoppingItemsLeft(int open, int total) {
    return '$open от $total остават';
  }

  @override
  String get shoppingAddItem => 'Добави продукт';

  @override
  String get shoppingToBuyHeader => 'За купуване';

  @override
  String get shoppingBoughtHeader => 'Купено';

  @override
  String get shoppingNoItems => 'В този списък още няма нищо.';

  @override
  String get shoppingRemoveItem => 'Премахни';

  @override
  String get shoppingDeleteList => 'Изтрий списъка';

  @override
  String get shoppingDeleteConfirm =>
      'Да изтрия ли този списък с всичко в него?';

  @override
  String get shoppingNotFound => 'Този списък вече не е наличен.';

  @override
  String get shoppingRejectedTitle =>
      'Някои промени в пазаруването не можаха да бъдат запазени';

  @override
  String get shoppingDismiss => 'Затвори';

  @override
  String get shoppingNeedsSync =>
      'Синхронизирайте веднъж, за да разпознае приложението домакинството ви, и опитайте пак.';

  @override
  String shoppingCommandLabel(String type) {
    String _temp0 = intl.Intl.selectLogic(type, {
      'createList': 'Нов списък',
      'addItem': 'Добавяне на продукт',
      'setPurchased': 'Купено / некупено',
      'removeItem': 'Премахване на продукт',
      'deleteList': 'Изтриване на списък',
      'purchaseWithExpense': 'Купено, с разход',
      'other': 'Промяна',
    });
    return '$_temp0';
  }

  @override
  String get receiptScan => 'Сканирай касов бон';

  @override
  String get insightsTitle => 'Анализ на разходите';

  @override
  String get insightsFindings => 'Какво се откроява';

  @override
  String get insightsRecommendations => 'Предложения';

  @override
  String get insightsNeedsReview =>
      'Асистентът не е сигурен в това, затова провери цифрите сам.';

  @override
  String substituteTitle(String name) {
    return 'Заместители на $name';
  }

  @override
  String get substituteFor => 'Намери заместител';

  @override
  String get substituteUse => 'Използвай този';

  @override
  String get substituteNone => 'Не са намерени заместители.';

  @override
  String get importTitle => 'Импортиране на рецепта';

  @override
  String get importFromText => 'Постави текста на рецептата';

  @override
  String get importFromUrl => 'Или адрес на уеб страница';

  @override
  String get importRead => 'Прочети рецептата';

  @override
  String get importCreate => 'Създай рецептата';

  @override
  String get importReview =>
      'Провери внимателно: асистентът не е сигурен, че е прочел всичко правилно.';

  @override
  String get importIngredients => 'Съставки';

  @override
  String get importSteps => 'Стъпки';

  @override
  String get importNothing => 'От това не можа да се прочете нищо.';

  @override
  String get importAction => 'Импортирай рецепта';

  @override
  String get importNeedsSync =>
      'Синхронизирай веднъж, за да познае приложението домакинството ти, и опитай пак.';

  @override
  String get aiTools => 'AI инструменти';

  @override
  String get aiCritique => 'Оцени рецептата';

  @override
  String get aiNutrition => 'Хранителна стойност';

  @override
  String get aiScale => 'Промени порциите';

  @override
  String get aiCalories => 'Калории';

  @override
  String get aiProtein => 'Протеини';

  @override
  String get aiCarbs => 'Въглехидрати';

  @override
  String get aiFat => 'Мазнини';

  @override
  String get aiFiber => 'Фибри';

  @override
  String get aiServingsFrom => 'Порции сега';

  @override
  String get aiServingsTo => 'Желани порции';

  @override
  String get aiScaleGo => 'Промени';

  @override
  String aiScaledFor(int n) {
    return 'За $n порции:';
  }

  @override
  String get suggestTitle => 'Предложи план';

  @override
  String get suggestName => 'Име на плана';

  @override
  String get suggestDays => 'Дни';

  @override
  String get suggestStart => 'Започва';

  @override
  String get suggestMeals => 'Хранения';

  @override
  String get suggestModeSingle => 'Бързо предложение';

  @override
  String get suggestModeMulti => 'Няколко асистента';

  @override
  String get suggestModeReviewed => 'С преглед и проверки';

  @override
  String get suggestGo => 'Предложи';

  @override
  String get suggestAccept => 'Създай този план';

  @override
  String get suggestApprove => 'Одобри и създай';

  @override
  String get suggestNotes => 'Бележки към прегледа (само ако се поиска)';

  @override
  String get suggestNone => 'Не са предложени хранения.';

  @override
  String get suggestChecks => 'Проверки';

  @override
  String suggestBlocked(String reason) {
    return 'Проверките спряха този план: $reason';
  }

  @override
  String get suggestNeedsHousehold =>
      'Синхронизирай веднъж, за да познае приложението домакинството ти, и опитай пак.';

  @override
  String get suggestUnknownRecipe => 'Рецепта, която още нямаш';

  @override
  String get shoppingFill => 'Добави от рецепта или план';

  @override
  String get shoppingFillRecipe => 'Рецепта';

  @override
  String get shoppingFillPlan => 'Седмичен план';

  @override
  String get shoppingFillGo => 'Добави';

  @override
  String get shoppingFillDone => 'Добавено към списъка.';

  @override
  String get planNew => 'Нов план';

  @override
  String get planNewName => 'Име на плана';

  @override
  String get planNewCreate => 'Създай';

  @override
  String get planNeedsHousehold =>
      'Синхронизирай веднъж, за да познае приложението домакинството ти, и опитай пак.';

  @override
  String get peopleNewHousehold => 'Ново домакинство';

  @override
  String get peopleHouseholdName => 'Име на домакинството';

  @override
  String get peopleAddPerson => 'Добави човек';

  @override
  String get peopleAddExisting => 'Добави човек от друго домакинство';

  @override
  String get peopleNoOthers => 'Всички вече са в това домакинство.';

  @override
  String get peopleName => 'Име';

  @override
  String get peopleGender => 'Пол';

  @override
  String get peopleDeleteHousehold => 'Изтрий домакинството';

  @override
  String get peopleDeleteHouseholdConfirm =>
      'Да се изтрие ли домакинството? Плановете, списъците и хората в него вече няма да са достъпни.';

  @override
  String get peopleDeletePerson => 'Изтрий човека';

  @override
  String get peopleDeletePersonConfirm => 'Да се изтрие ли този човек?';

  @override
  String get peopleDone => 'Запазено.';

  @override
  String enumsGender(String value) {
    String _temp0 = intl.Intl.selectLogic(value, {
      'v1': 'Мъж',
      'v2': 'Жена',
      'v3': 'Друго',
      'other': 'Друго',
    });
    return '$_temp0';
  }

  @override
  String get planEditPeople => 'Редактирай порции и бележки';

  @override
  String get planWhose => 'Чие хранене?';

  @override
  String get planAssignedRecipe => 'Рецепта';

  @override
  String get planPortion => 'Множител на порции';

  @override
  String get planNotes => 'Бележки';

  @override
  String get suggestSource => 'Източник на рецептите';

  @override
  String get suggestSourceAll => 'Всички рецепти';

  @override
  String get suggestSourceManual => 'Само създадените ръчно';

  @override
  String get suggestSourceImported => 'Само импортираните';

  @override
  String get suggestOrigin => 'Вид рецепта';

  @override
  String get suggestOriginAll => 'Всички';

  @override
  String get suggestPriority => 'Продукти за изразходване';

  @override
  String get suggestPriorityHint =>
      'Предпочитат се рецепти, които ги използват.';

  @override
  String suggestWho(String meal) {
    return 'Кой яде: $meal';
  }

  @override
  String get statsTitle => 'Статистика на готвенето';

  @override
  String get statsDescription => 'Колко пъти сте готвили всяка рецепта.';

  @override
  String get statsEmpty =>
      'Още нищо не е сготвено. Натиснете „Сготвих го“ на рецепта.';

  @override
  String get statsLastCooked => 'Последно сготвено';

  @override
  String statsTimes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count пъти',
      one: '1 път',
    );
    return '$_temp0';
  }

  @override
  String get unitsTitle => 'Мерни единици';

  @override
  String get unitsAdd => 'Добавяне на единица';

  @override
  String get unitsName => 'Име, напр. грам';

  @override
  String get unitsAbbreviation => 'Кратко, напр. г';

  @override
  String get unitsAddAction => 'Добави';

  @override
  String get unitsDelete => 'Изтрий';

  @override
  String get unitsEmpty => 'Още няма единици.';

  @override
  String unitsConfirmDelete(String name) {
    return 'Да се изтрие ли единицата „$name“?';
  }

  @override
  String get settingsTheme => 'Цветова тема';

  @override
  String settingsThemeName(String id) {
    String _temp0 = intl.Intl.selectLogic(id, {
      'warm': 'Топла и земна',
      'fresh': 'Свежа и зелена',
      'indigo': 'Модерно индиго',
      'other': '$id',
    });
    return '$_temp0';
  }

  @override
  String get cookedBy => 'Кой готви';

  @override
  String historyBy(String names) {
    return 'Готвил(и): $names';
  }

  @override
  String get settingsClearData => 'Изчисти всички мои данни';

  @override
  String get settingsClearDataAction => 'Изтрий всичко';

  @override
  String get settingsClearDataWarning =>
      'Това ще изтрие завинаги всичките ви рецепти, хора, домакинства, планове за хранене, списъци за пазаруване и разходи. Действието е необратимо. Сигурни ли сте?';

  @override
  String get settingsClearDataDone => 'Всичките ви данни бяха изтрити.';

  @override
  String get filterTitle => 'Филтри';

  @override
  String get filterType => 'Вид';

  @override
  String get filterAll => 'Всички';

  @override
  String get filterSource => 'Източник';

  @override
  String get filterSourceManual => 'Създадени ръчно';

  @override
  String get filterSourceImported => 'Импортирани';

  @override
  String get filterOrigin => 'Произход';

  @override
  String get filterStars => 'Оценка';

  @override
  String filterStarsUp(int n) {
    return '$n звезди и повече';
  }

  @override
  String get filterApply => 'Покажи';

  @override
  String get filterClear => 'Изчисти филтрите';

  @override
  String get cookTimer => 'Таймер';

  @override
  String get cookTimerStart => 'Старт';

  @override
  String get cookTimerCustom => 'Минути';

  @override
  String cookTimerMinutes(int n) {
    return '$n мин';
  }

  @override
  String cookTimerSeconds(int n) {
    return '$n сек';
  }

  @override
  String cookTimerHint(String label) {
    return 'Таймер $label';
  }

  @override
  String cookTimerDone(String label) {
    return 'Таймерът приключи: $label';
  }

  @override
  String get cookTimerLeave =>
      'Таймер още върви. Ако излезете сега, той спира.';

  @override
  String get cookTimerLeaveAction => 'Излез';

  @override
  String get homeToday => 'Днес';

  @override
  String get homeCook => 'Готви';

  @override
  String get homeShopping => 'Пазаруване';

  @override
  String get settingsBrightness => 'Светла или тъмна';

  @override
  String get settingsBrightnessSystem => 'Телефон';

  @override
  String get settingsBrightnessLight => 'Светла';

  @override
  String get settingsBrightnessDark => 'Тъмна';

  @override
  String get homePeople => 'Хора';

  @override
  String get homeStats => 'Статистика';

  @override
  String get homePickRecipe => 'Избери рецепта';

  @override
  String get statsTabOverview => 'Обзор';

  @override
  String get statsTabRanking => 'Класация';

  @override
  String get statsTabCalendar => 'Календар';

  @override
  String get statsTabBreakdown => 'Разбивка';

  @override
  String get statsPeriodWeek => 'Седмица';

  @override
  String get statsPeriodMonth => 'Месец';

  @override
  String get statsPeriodYear => 'Година';

  @override
  String get statsPeriodAll => 'Всичко';

  @override
  String get statsPeriodPrevious => 'По-рано';

  @override
  String get statsPeriodNext => 'По-късно';

  @override
  String get statsKpiTimes => 'пъти готвено';

  @override
  String get statsKpiRecipes => 'различни рецепти';

  @override
  String get statsKpiServings => 'порции';

  @override
  String get statsKpiStreak => 'най-дълга серия';

  @override
  String statsDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count дни',
      one: '1 ден',
    );
    return '$_temp0';
  }

  @override
  String statsStreakNow(String days) {
    return 'сега: $days';
  }

  @override
  String statsMore(int count) {
    return '$count повече от преди';
  }

  @override
  String statsLess(int count) {
    return '$count по-малко от преди';
  }

  @override
  String get statsSame => 'колкото преди';

  @override
  String get statsByDay => 'ПО ДНИ';

  @override
  String get statsByWeek => 'ПО СЕДМИЦИ';

  @override
  String get statsByMonth => 'ПО МЕСЕЦИ';

  @override
  String get statsByYear => 'ПО ГОДИНИ';

  @override
  String get statsMostCooked => 'НАЙ-ГОТВЕНИ';

  @override
  String statsForgottenNudge(String name, String days) {
    return '$name не е готвено от $days.';
  }

  @override
  String get statsOpenRecipe => 'Отвори рецептата';

  @override
  String get statsSortMost => 'Най-често';

  @override
  String get statsSortForgotten => 'Забравени';

  @override
  String get statsSortNew => 'Нови';

  @override
  String get statsSortBest => 'Най-високо оценени';

  @override
  String get statsFilterType => 'Тип';

  @override
  String get statsFilterOrigin => 'Кухня';

  @override
  String get statsFilterCook => 'Кой';

  @override
  String get statsFilterAny => 'всички';

  @override
  String get statsFilterClear => 'Изчисти филтрите';

  @override
  String statsLastOn(String date) {
    return 'последно $date';
  }

  @override
  String statsFirstOn(String date) {
    return 'за първи път $date';
  }

  @override
  String get statsNothingInPeriod => 'Нищо не е готвено в този период.';

  @override
  String get statsNothingMatches => 'Нищо не отговаря на филтрите.';

  @override
  String statsDaysWithCooking(int cooked, int total) {
    return '$cooked от $total дни с готвене';
  }

  @override
  String statsStreakChip(String days) {
    return 'серия: $days';
  }

  @override
  String get statsPickDay => 'Докоснете ден, за да видите какво е готвено.';

  @override
  String statsServings(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count порции',
      one: '1 порция',
    );
    return '$_temp0';
  }

  @override
  String statsCookedBy(String names) {
    return 'готвили: $names';
  }

  @override
  String get statsByType => 'ПО ТИП ЯСТИЕ';

  @override
  String get statsByCook => 'КОЙ ГОТВИ';

  @override
  String get statsByWeekday => 'ПО ДНИ ОТ СЕДМИЦАТА';

  @override
  String get statsByOrigin => 'КУХНЯ';

  @override
  String get statsUnknown => 'Не е отбелязано';

  @override
  String get statsTimesShort => 'пъти';
}

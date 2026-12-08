class AppSettings {
  const AppSettings({
    this.languageCode = 'bg',
    this.pullIntervalHours = 6,
    this.cookingReadAloud = false,
    this.theme = 'fresh',
  });

  static const minPullIntervalHours = 1;
  static const maxPullIntervalHours = 24;

  final String languageCode;
  final int pullIntervalHours;

  /// Cooking mode speaks each step when it is shown. Off by default: the app is quiet unless asked (V0.4).
  final bool cookingReadAloud;

  /// `warm`, `fresh` or `indigo`.
  final String theme;

  AppSettings copyWith({String? languageCode, int? pullIntervalHours, bool? cookingReadAloud, String? theme}) => AppSettings(
        languageCode: languageCode ?? this.languageCode,
        pullIntervalHours: pullIntervalHours ?? this.pullIntervalHours,
        cookingReadAloud: cookingReadAloud ?? this.cookingReadAloud,
        theme: theme ?? this.theme,
      );
}

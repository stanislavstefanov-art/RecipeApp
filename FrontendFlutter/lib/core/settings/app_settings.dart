class AppSettings {
  const AppSettings({this.languageCode = 'bg', this.pullIntervalHours = 6});

  static const minPullIntervalHours = 1;
  static const maxPullIntervalHours = 24;

  final String languageCode;
  final int pullIntervalHours;

  AppSettings copyWith({String? languageCode, int? pullIntervalHours}) => AppSettings(
        languageCode: languageCode ?? this.languageCode,
        pullIntervalHours: pullIntervalHours ?? this.pullIntervalHours,
      );
}

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_settings.dart';

/// Overridden in main() with the loaded instance.
final sharedPreferencesProvider = Provider<SharedPreferences>((ref) => throw UnimplementedError('override in main'));

final settingsProvider = NotifierProvider<SettingsController, AppSettings>(SettingsController.new);

/// Device-wide (not per user): app language and how often to check for server changes.
class SettingsController extends Notifier<AppSettings> {
  static const _languageKey = 'settings.language';
  static const _intervalKey = 'settings.pullIntervalHours';

  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);

  @override
  AppSettings build() {
    final language = _prefs.getString(_languageKey);
    final hours = _prefs.getInt(_intervalKey);
    final validHours =
        hours != null && hours >= AppSettings.minPullIntervalHours && hours <= AppSettings.maxPullIntervalHours;
    return AppSettings(
      languageCode: language == 'en' ? 'en' : 'bg',
      pullIntervalHours: validHours ? hours : 6,
    );
  }

  Future<void> setLanguage(String code) async {
    await _prefs.setString(_languageKey, code);
    state = state.copyWith(languageCode: code);
  }

  Future<void> setPullIntervalHours(int hours) async {
    await _prefs.setInt(_intervalKey, hours);
    state = state.copyWith(pullIntervalHours: hours);
  }
}

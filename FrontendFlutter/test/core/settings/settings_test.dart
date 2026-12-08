import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipes_flutter/core/settings/settings_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<ProviderContainer> _container(Map<String, Object> values) async {
  SharedPreferences.setMockInitialValues(values);
  final prefs = await SharedPreferences.getInstance();
  return ProviderContainer(overrides: [sharedPreferencesProvider.overrideWithValue(prefs)]);
}

void main() {
  test('defaults: Bulgarian, 6 hours', () async {
    final c = await _container({});
    addTearDown(c.dispose);
    expect(c.read(settingsProvider).languageCode, 'bg');
    expect(c.read(settingsProvider).pullIntervalHours, 6);
  });

  test('out-of-range interval falls back to 6', () async {
    final c = await _container({'settings.pullIntervalHours': 99});
    addTearDown(c.dispose);
    expect(c.read(settingsProvider).pullIntervalHours, 6);
  });

  test('changes are persisted', () async {
    final c = await _container({});
    addTearDown(c.dispose);
    await c.read(settingsProvider.notifier).setLanguage('en');
    await c.read(settingsProvider.notifier).setPullIntervalHours(12);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('settings.language'), 'en');
    expect(prefs.getInt('settings.pullIntervalHours'), 12);
  });

  test('light or dark follows the phone until chosen, is persisted, and an unknown saved value falls back', () async {
    final c = await _container({'settings.themeMode': 'nonsense'});
    addTearDown(c.dispose);
    expect(c.read(settingsProvider).themeMode, ThemeMode.system);

    await c.read(settingsProvider.notifier).setThemeMode(ThemeMode.dark);

    final prefs = await SharedPreferences.getInstance();
    expect(c.read(settingsProvider).themeMode, ThemeMode.dark);
    expect(prefs.getString('settings.themeMode'), 'dark');
  });

  test('the colour theme defaults to fresh, is persisted, and an unknown saved one falls back', () async {
    final c = await _container({'settings.theme': 'nonsense'});
    addTearDown(c.dispose);
    expect(c.read(settingsProvider).theme, 'fresh');

    await c.read(settingsProvider.notifier).setTheme('indigo');
    await c.read(settingsProvider.notifier).setTheme('purple'); // not a theme: ignored

    final prefs = await SharedPreferences.getInstance();
    expect(c.read(settingsProvider).theme, 'indigo');
    expect(prefs.getString('settings.theme'), 'indigo');
  });
}

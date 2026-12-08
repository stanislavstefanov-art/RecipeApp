import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipes_flutter/core/settings/settings_providers.dart';
import 'package:recipes_flutter/core/theme/app_theme.dart';
import 'package:recipes_flutter/features/settings/screens/settings_screen.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/edit_harness.dart';

void main() {
  test('each theme has its own colours, light and dark', () {
    final primaries = {for (final id in appThemeIds) buildLightTheme(id).colorScheme.primary};
    final dark = {for (final id in appThemeIds) buildDarkTheme(id).colorScheme.primary};

    expect(primaries.length, 3);
    expect(dark.length, 3);
    expect(buildDarkTheme('warm').brightness, Brightness.dark);
  });

  test('an unknown theme id gets the default colours', () {
    expect(themeSeed('nope'), themeSeed(defaultThemeId));
  });

  testWidgets('Settings lists the three themes and picking one saves it', (tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final h = EditHarness.create();
    addTearDown(h.dispose);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await pumpRouted(tester, [GoRoute(path: '/', builder: (_, _) => const SettingsScreen())], '/',
        [...h.overrides, sharedPreferencesProvider.overrideWithValue(prefs)]);

    expect(find.text('Warm & Earthy'), findsOneWidget);
    expect(find.text('Fresh & Green'), findsOneWidget);
    expect(find.text('Indigo Modern'), findsOneWidget);
    await tester.tap(find.byKey(const Key('theme-indigo')));
    await tester.pumpAndSettle();

    expect(prefs.getString('settings.theme'), 'indigo');
    await unmountAll(tester);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/l10n/app_localizations.dart';
import 'core/routing/router.dart';
import 'core/settings/settings_providers.dart';
import 'core/theme/app_theme.dart';

class RecipesApp extends ConsumerWidget {
  const RecipesApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final language = ref.watch(settingsProvider.select((s) => s.languageCode));
    final theme = ref.watch(settingsProvider.select((s) => s.theme));
    final themeMode = ref.watch(settingsProvider.select((s) => s.themeMode));
    return MaterialApp.router(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      locale: Locale(language),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      theme: buildLightTheme(theme),
      darkTheme: buildDarkTheme(theme),
      themeMode: themeMode,
      routerConfig: ref.watch(routerProvider),
    );
  }
}

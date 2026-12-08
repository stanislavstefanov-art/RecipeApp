import 'package:flutter/material.dart';

/// The colour themes of the web app (Settings, Appearance): `warm` (amber), `fresh` (emerald) and `indigo`.
/// The phone started out green, so `fresh` is the default.
const appThemeIds = ['warm', 'fresh', 'indigo'];
const defaultThemeId = 'fresh';

/// The brand colour of each theme (the web's `--brand-600`).
Color themeSeed(String id) => switch (id) {
      'warm' => const Color(0xFFD97706),
      'indigo' => const Color(0xFF4F46E5),
      _ => const Color(0xFF059669),
    };

ThemeData buildLightTheme([String id = defaultThemeId]) => ThemeData(colorSchemeSeed: themeSeed(id), useMaterial3: true);

ThemeData buildDarkTheme([String id = defaultThemeId]) =>
    ThemeData(colorSchemeSeed: themeSeed(id), brightness: Brightness.dark, useMaterial3: true);

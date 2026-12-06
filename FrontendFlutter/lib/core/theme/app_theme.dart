import 'package:flutter/material.dart';

const _seed = Color(0xFF2E7D32);

ThemeData buildLightTheme() => ThemeData(colorSchemeSeed: _seed, useMaterial3: true);

ThemeData buildDarkTheme() => ThemeData(colorSchemeSeed: _seed, brightness: Brightness.dark, useMaterial3: true);

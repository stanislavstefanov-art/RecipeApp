# FL-13 Colour themes

**Parity:** the Angular app lets the user pick a colour theme (Settings, Appearance): Warm & Earthy (amber, its default), Fresh & Green (emerald) and Indigo Modern. The phone had one fixed green theme.

## Decisions
- The phone keeps its current green look by default: `fresh` is the default theme (the web's default is `warm`). The seed colours are the web's `--brand-600` of each palette (`#D97706`, `#059669`, `#4F46E5`); the phone derives the rest with Material 3 (`colorSchemeSeed`) and still follows the device's light/dark setting.
- Stored on the device only (`settings.theme` in shared preferences, like language); not per user and not synced.
- An unknown saved value falls back to the default, and `setTheme` ignores unknown ids.
- The web's shell colours (header gradient and so on) are not copied: the phone has its own Material layout.

## Behaviour
Settings, "Colour theme": three radio rows, each with a colour dot. The change applies at once and is remembered.

## Tests
`test/core/settings/settings_test.dart` (default, persisted, fallback, unknown id ignored) and `test/core/theme/theme_test.dart` (distinct colours per theme in light and dark, unknown id gets the default, the Settings rows and saving a pick).

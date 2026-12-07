# RecipesApp — Flutter (Android)

Offline-first Android client for the RecipesApp API. Third, independent frontend (see
`Docs/adr/0003-flutter-android-frontend.md`).

- **FL-1** (`Docs/specs/FL-1-flutter-foundation.md`): sign-in, sync pull, recipes read-only.
- **FL-2** (`Docs/specs/FL-2-offline-recipe-editing.md`): create and edit recipes offline (name, attributes,
  ingredients, steps, ratings). Edits are applied locally at once and queued in an outbox; the next sync pushes them,
  then pulls. An edit that someone else also changed on the same field is never overwritten silently: it appears under
  **Changes needing attention** (Keep mine / Keep server / Discard). Deletes and image upload come in FL-2.1.

## Commands (from `FrontendFlutter/`)

```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs   # drift code
flutter gen-l10n                                           # ARB -> AppLocalizations
flutter analyze
flutter test
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:5106
```

## Running against the local API

1. From the repo root: `dotnet run --project Backend/src/Recipes.Api` (mock mode seeds `demo@local` / `demo1234`).
2. **Emulator:** the default `API_BASE_URL` (`http://10.0.2.2:5106`) reaches the host's `localhost:5106`.
3. **Physical phone:** run the API with `--launch-profile http-lan` (listens on all interfaces, so allow it through
   the Windows firewall), then `flutter run --dart-define=API_BASE_URL=http://<pc-lan-ip>:5106`.
4. Debug builds allow plain HTTP; release builds are HTTPS-only.

## Notes

- One local database per user (`recipes_<userId>`); logging out keeps it on the device.
- Languages: Bulgarian (default) and English, chosen in Settings (not from the device language). Translations are
  `lib/core/l10n/app_{bg,en}.arb`; enum labels are ICU `select` messages keyed `v<int>`, e.g.
  `l10n.enumsRecipeType('v${recipe.recipeType}')`.
- In widget tests that watch a drift stream, call `unmountScreen(tester)` at the end (see `test/support/pump_app.dart`).

## Cooking mode and voice

Recipe screen → the cooking-pot action opens cooking mode (`/recipes/:id/cook`): one big step at a time, screen kept on,
works offline. Speech is **platform only** (Android recognizer and TextToSpeech; nothing is recorded or sent anywhere),
quiet by default, in the in-app language. Pure interpretation lives in `lib/core/voice/` (`cooking_commands.dart`,
`step_speech.dart`); `platform_voice.dart` is the only file that touches the plugins, behind the ports in
`voice_ports.dart` so tests use fakes (`test/support/fake_voice.dart`). The command vocabulary is shared with the other
apps in `Docs/voice-vocabulary.json` (`domains.cooking`), and `test/core/voice/cooking_commands_test.dart` runs that
file's test vectors. Spec, conformance table and the manual device checklist: `Docs/specs/FL-4-cooking-mode-and-voice.md`.

## Launcher icon

Chef's hat with a utensil medal (see `Docs/specs/FL-ICON-1-launcher-icon.md`). The SVGs in `assets/icon/src` are the source of truth; after editing one run:

```powershell
pwsh tool/icon/render-icons.ps1
dart run flutter_launcher_icons
python tool/icon/verify_icons.py
```

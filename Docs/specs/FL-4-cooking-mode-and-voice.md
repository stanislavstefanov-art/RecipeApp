# FL-4 — Cooking mode and voice (Flutter app)

The reason the Flutter app exists (ADR 0003): hands-busy cooking. Android only, no backend change, no new sync.
Builds on FL-1/FL-2 (recipes are already on the phone, so cooking mode works with no connection).

Voice follows `Docs/VOICE-REQUIREMENTS.md` (V0.x rules, V1, V2, V4) and `Docs/voice-vocabulary.json`. Platform
recognizer and TextToSpeech only; the language is the app's in-app language setting (bg / en), never the device's.

## Decisions taken without a gate (owner: "no stops for approvals")

- **Scope.** Cooking mode, read-aloud, voice commands, dictation into the recipe-edit fields. **Voice add to shopping
  list moves to FL-3** (there is no shopping list on the phone yet); the roadmap row for FL-3 now says so.
- **Quiet by default (V0.4).** Opening cooking mode, moving between steps and syncing never speak. Speech happens on
  a speaker tap, on the voice command "repeat", or, if the owner turns on **Settings → Cooking mode → Read each step
  aloud**, when a step is shown. That setting is off by default.
- **No always-on listening.** One tap on the mic = one listening session (V0.7, no background audio, no wake word).
  A wake word would need a continuous microphone and a non-platform recognizer, which V0.1 forbids.
- **Voice vocabulary is a shared file.** The cooking commands are added to `Docs/voice-vocabulary.json` under
  `domains.cooking` (EN + BG, test vectors); the Dart tests read the shared file, so the app cannot drift from it.
- **Digits only** for "step 3" (spelled-out numbers are a known gap in every app, per the requirement).
- **Finish** on the last step just closes cooking mode. Logging "I cooked this" is FL-5.
- **No new permission prompts of our own.** `speech_to_text` asks for the microphone the first time the mic is used
  (V1: lazy, on first `listen`). Nothing is recorded or kept.

## What ships

### Cooking mode (`/recipes/:id/cook`, reached from a "Cook" action on the recipe screen)
- Full-screen, large text: "Step 2 of 5", the instruction, a progress bar. Back / Next buttons (Next becomes Finish on
  the last step). A speaker button (becomes Stop while speaking), a mic button, and an ingredients button (bottom sheet).
- The screen stays awake while cooking mode is open and is released when it closes or the app leaves the foreground.
- A recipe with no steps shows a plain "This recipe has no steps yet." line; the Cook action is hidden for it.
- If a sync changes the steps while cooking, the current position is clamped, never an error.
- Spoken step text: `Step {n} of {total}: {instruction}` / `Стъпка {n} от {total}: {instruction}` at rate 0.48 in the
  UI language (V2). Starting any new speech stops the old one first.
- Speech stops when the user leaves the screen, moves to another step, taps Stop, or the app goes to the background (V0.5).

### Voice commands (mic button, one session)
Whole utterance, lower-cased, punctuation removed, must equal a phrase (like V4). Anything else = Unrecognized
("Sorry, I didn't understand that command"); no guessing.

| Command | English | Bulgarian |
|---|---|---|
| next | next, next step, go next, continue | напред, следваща, следваща стъпка, следващата стъпка, продължи |
| back | back, previous, previous step, go back | назад, предишна, предишна стъпка, предишната стъпка |
| repeat (read this step) | repeat, again, say again, read again, read it again | повтори, пак, прочети пак, прочети отново |
| first step | start over, first step, restart | от началото, първа стъпка |
| ingredients | ingredients, show ingredients | съставки, съставките, покажи съставките |
| stop talking | stop, be quiet, quiet | стоп, спри, мълчи |
| go to step N | step 3, go to step 3 | стъпка 3, отиди на стъпка 3 |

A trailing "please" / "моля" is ignored. "step 9" on a 5-step recipe is Unrecognized, not clamped.

### Dictation (V1) into the recipe-edit fields
A mic button on the text dialogs that already exist (new recipe name / rename, step instruction) and on the ingredient
name field. It fills the field verbatim (appends if the field has text); nothing is parsed or saved by voice. The same
shared "Listening…" dialog is used by the commands and dictation: live partial text, Cancel, closes by itself on the
final result.

### Failure (V0.6)
Recognizer missing, microphone denied, or TTS failing shows **one** plain line in a snackbar ("Voice input isn't
available right now." / "Could not read this aloud.") and the screen keeps working. No retry loop.

### Settings
New section "Cooking mode" with one switch: "Read each step aloud" (default off), device-wide like the language.

## Technical design

- `lib/core/voice/` — pure core, no platform imports (V0.3):
  `voice_language.dart` (bg/en → recognizer and TTS tags, rate 0.48), `cooking_commands.dart` (`parseCookingCommand`,
  sealed `CookingCommand`), `step_speech.dart` (spoken wording).
- Thin wrappers behind interfaces so tests use fakes: `SpeechInput` (speech_to_text), `SpeechOutput` (flutter_tts, with a
  `speaking` listenable), `ScreenAwake` (wakelock_plus). Providers in `voice_providers.dart`, overridden in tests.
- `listening_dialog.dart` — `listenOnce(...)` returns `heard(text)`, `cancelled` or `unavailable`.
- Android manifest: `RECORD_AUDIO` and `<queries>` for `android.speech.RecognitionService` and
  `android.intent.action.TTS_SERVICE` (Android 11+ package visibility).
- Packages (same family as ToDoApp): `speech_to_text`, `flutter_tts`, `wakelock_plus`.

## Conformance (V-rules, for the Flutter app)

| Rule | Status |
|---|---|
| V0.1 platform only | Implemented (platform recognizer and TTS; no network, no model, no key) |
| V0.2 UI language | Implemented (in-app bg/en; anything else is not possible in this app) |
| V0.3 pure core | Implemented (`lib/core/voice/*` pure, wrappers thin) |
| V0.4 quiet by default | Implemented (speaks only on tap, command, or the opt-in setting) |
| V0.5 speech stops | Implemented (leave screen, change step, Stop, background) |
| V0.6 plain failure line | Implemented |
| V0.7 one recognizer | Implemented (single shared `SpeechInput`; second start while active is refused) |
| V0.8 tone | Implemented (neutral wording, no urgency) |
| V0.9 strings in EN and BG | Implemented |
| V0.10 sensitive content | N/A (recipes are not sensitive; nothing private is spoken) |
| V1 dictation | Implemented (recipe name, step, ingredient name) |
| V2 TTS rate 0.48 | Implemented |
| V3 quick add | N/A here (recipes are not created from one phrase); voice add to a shopping list comes with FL-3 |
| V4 commands | Implemented as a cooking-domain vocabulary (no delete or complete) |
| V5 briefing | N/A (no day schedule in this app) |
| V6 background reminders | N/A (no start-time items) |
| V7 settings keys | N/A (no reminders); the one setting is `settings.cookingReadAloud` |
| V8 tests and docs | Unit + widget tests, shared vectors; manual device checklist below |

## Manual device checklist
1. Open a recipe with steps → Cook: screen stays on past the normal timeout; Back/Next work; Finish closes.
2. Nothing is spoken on open or on Next (setting off). Tap the speaker: step is read in the app language; tap again: stops.
3. Switch the setting on: each step is read when shown; leaving the screen stops it.
4. Mic → say "next" / "назад" / "repeat" / "step 2": the screen follows. Say gibberish: the plain line, no crash.
5. Deny the microphone permission: plain line, buttons still work.
6. Home button while speaking: speech stops. Return: screen still on the same step.
7. Dictate a step and an ingredient name in Bulgarian and in English (switch the in-app language).
8. Airplane mode: everything above still works (recipes are local).

## Verification

- `flutter analyze` clean; `flutter test`: 241 tests pass (179 before this feature): the shared vector file run in both
  languages, the cooking screen (quiet by default, stop on leave / step change / background, read-aloud setting, every
  command, denied microphone, failing TTS, position clamp), dictation into the three fields, and the settings switch.
- Found by those tests, fixed before merge: `ref.read` first happening inside `dispose()` (would have thrown when
  leaving cooking mode without ever using the microphone), and a bottom snackbar covering the Back/Next buttons (now
  floating above them).
- Debug APK builds with the three plugins (the manifest has `RECORD_AUDIO` and the two `<queries>`).
- **Not yet done:** the manual device checklist above on the phone (microphone permission prompt, a real Bulgarian
  recognizer and voice, screen-awake timing). Platform speech cannot be exercised in unit tests.

## Non-goals
Wake word, continuous listening, spelled-out numbers, timers ("set a timer for 10 minutes" — candidate FL-4.1),
shopping-list voice add (FL-3), cooking log (FL-5), Whisper or any model download.

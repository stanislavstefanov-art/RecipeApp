# Voice Requirements (v1) — for every app in the LifeStyleBuddy ecosystem

**Status:** Proposed v1, drafted 2026-10-03 from the owner's two decisions (below). Not yet adopted by any app's own
spec. Companion data file: `voice-vocabulary.json` (the vocabulary and spoken wording, with test vectors).

**Source of truth for behaviour:** the ToDoApp Flutter implementation (it shipped and was confirmed on device) and its
`docs/design/voice-capabilities-prompt.md`. This document turns that prompt into a checkable requirement and folds in
what SportActivityTracker and LifeStyleBuddy already do better. Where this file and the prompt differ, this file wins
and the differences are listed in "What changed versus the ToDoApp prompt".

## Why a requirement and not a prompt

The apps are used by one person, back to back, by voice. A phrase must mean the same thing in every app, and an app
must stay quiet in the same situations. A copy-paste prompt cannot be audited; this can. Each app records a
conformance line per capability (see "Conformance").

## Decisions (owner, 2026-10-03 — change only via the owner)

1. **Save rule.** Voice that creates or changes an *activity that later syncs to the ActivityHub* is **pre-filled for
   review and never saved by the voice step itself** (SportActivityTracker's stance: advisory, never auto-applied).
   Low-stakes **local** items that never reach the hub (a todo) may save immediately, with a visible Undo or Edit.
2. **Recognizer and language.** The **platform recognizer** and the platform TextToSpeech engine, with the language
   taken from the **app's UI language** (EN or BG). Whisper or any downloaded model is **not** a conformant recognizer.
   An app with no UI localization must add a UI-language setting before it can claim voice input in Bulgarian; until
   then it is English-only, stated plainly.

## Shared rules (apply to every capability)

- **V0.1 Platform only.** Android recognizer and TextToSpeech. No cloud speech API, no network call, no model download,
  no API key, no account. No audio is recorded or kept by the app.
- **V0.2 Language.** `en` and `bg`, chosen from the UI language, never the device language. Recognizer tags `en_US` /
  `bg_BG`; TTS tags `en-US` / `bg-BG`. The one code drives the recognizer, the parsers and the spoken wording. Anything
  else: English for parsing, device default voice for speaking. Mixed-language speech is not supported (known limit).
- **V0.3 Pure core, thin wrapper.** Interpreting speech and building spoken text is plain code with no platform imports,
  unit-tested in both languages. Only a thin wrapper touches the recognizer and TTS plugins.
- **V0.4 Quiet by default.** Nothing is spoken unless the user asked for it by a tap, a command or a setting they
  turned on. Opening a screen, paging, scrolling or syncing never speaks.
- **V0.5 Speech stops.** Spoken output stops when the user leaves the screen, pages to other content, taps stop, or the
  app goes to the background. (Background *reminders* in V6 are the one deliberate exception: the user turned them on.)
- **V0.6 Failure is a plain line, never a broken screen.** If the recognizer is missing, the permission is denied, or
  TTS fails, the screen keeps working and shows **one plain, non-alarming line** (for example "Could not read this
  aloud."). No stack trace, no retry loop, no crash. A failure never blocks the flow it decorates.
- **V0.7 One recognizer at a time.** The recognizer is a single shared instance; a second session cannot start while one
  is active (double tap, second long-press).
- **V0.8 Tone.** Spoken and written wording never uses guilt, loss-aversion or manufactured urgency. LifeStyleBuddy
  enforces this by a banned-phrase test; any app that speaks a reminder should do the same for its own strings.
- **V0.9 Strings.** Every user-facing string exists in EN and BG. Spoken wording comes from `voice-vocabulary.json`
  where an entry exists, so the apps cannot drift.
- **V0.10 Sensitive content is never spoken unprompted.** Briefings, reminders and confirmations never read out mood or
  journal content, or anything the user marked private, because others may overhear. Such text is spoken only when the
  user taps read-aloud on that specific item. Dictation *into* a private field is fine (it fills the field and goes
  nowhere else). This follows the hub rule that mood and journal entries never enter the ActivityHub.

## Capabilities

Each app marks every capability **Implemented**, **N/A** (with the domain reason) or **Gap** (with a plan). Skipping
silently is not allowed; adapting silently is not allowed.

### V1 Dictation (speech to text field)
- `listen(onResult(text, isFinal), languageCode, listenFor = 20 s, pauseFor = 3 s)` returns `false` if the microphone
  permission is denied or no recognizer exists, otherwise `true`; partial results arrive as they settle.
- `stop()` finishes and delivers; `cancel()` discards. The permission is requested lazily on the first `listen`; the
  recognizer is initialised once and reused.
- Manifest: `RECORD_AUDIO`, and `<queries>` for `android.speech.RecognitionService` and the TTS service intent so both
  are visible on Android 11+.
- UI: a mic button on text fields that accept dictation (fills the field verbatim, no parsing) and one shared
  "Listening…" dialog with live partial text, cancel, and self-close on the final result. If `listen` returns `false`,
  close the dialog and show the V0.6 line. If the dialog is dismissed while the recognizer is still starting, stop it as
  soon as it has started.

### V2 Speech output (TTS)
- `speak(text, languageCode)`: set the language tag if known, speech rate **0.48**, stop any current speech first, then
  speak. `stop()` is available. An app that reads long text (a review, a recommendation) shows a speaker button that
  becomes a stop button while speaking and returns to the speaker state by itself when speech finishes.

### V3 Quick add by voice (phrase to new item)
- Pure `parse(spokenText, now, languageCode)` returning `{title, dueDate?, priority?}`, using the priority and date
  vocabulary in `voice-vocabulary.json`: case-insensitive substring match, matched phrases removed from the title.
- Dates are checked in the order today, tomorrow, weekday. A weekday resolves to the first such weekday **strictly after
  today**. A recognised date always gets the fixed time **09:00**; there is no time-of-day parsing. Title is the
  remaining text with whitespace collapsed, or the whole utterance if nothing remains.
- Accepted rough edges (do not "fix"): substring matching, and connectors next to a stripped date stay in the title
  ("call mom on monday" gives "call mom on").
- **Save rule (Decision 1).** Local-only items: save, then show `Added "{title}"` with an Edit action. Hub-bound
  activities: open the pre-filled form and save only when the user confirms; speaking a confirmation is allowed but it
  must say what was *heard* ("I heard…"), not what was *saved*.

### V4 Hands-free commands (complete / delete by title)
- Pure `match(spokenText, items, languageCode)` returning `Complete(item)`, `Delete(item)` or `Unrecognized`, using the
  command patterns in `voice-vocabulary.json`; the whole lower-cased, trimmed utterance must match a pattern.
- `<x>` may carry one date word to tell same-titled items apart (calendar day only). Tiers: exact title, then substring
  in either direction; complete ignores items already done. **Any tie at the best tier is `Unrecognized`** — never guess.
- Feedback: `Completed "{title}"`, `Deleted "{title}"`, or "Sorry, I didn't understand that command". Deleting also
  cancels the item's notifications and voice alerts. For hub-bound data a voice **delete** is out of scope (the hub has no
  tombstones); an app may offer voice *complete* only where the domain has such a state.

### V5 Spoken briefing ("read my day")
- A menu entry. Speak the intro (singular or plural) then the items joined by ", ", each "{title} at {HH:mm}"; speak the
  empty line when there are none. Wording is in `voice-vocabulary.json`.

### V6 Voice reminders (spoken alert near a start time, also in the background)
- Settings section "Voice reminders": toggle (default **off**), lead time from presets **5 / 10 / 15 / 30** minutes
  (default 10), and a "Test voice" button that speaks the sample and reports which voice was used (the language's voice,
  the device default, or none installed).
- When on, every item with a notification gets a heads-up at `start - lead` and a start alert at `start`. A heads-up
  already past, a start alert already past, and completed items get nothing. One reminder-sync seam handles the
  notification and both alerts together; changing the toggle, lead or app language re-plans every upcoming item. A pure
  planner `plan(item, lead, now, languageCode)` returns 0 to 2 alerts `{requestCode, at, text, localeTag}`; codes are the
  notification id (start) and notification id + 1,000,000 (heads-up).
- Native: `AlarmManager.setAlarmClock` per alert, a `BroadcastReceiver` using `goAsync()`, `TextToSpeech` with
  `USAGE_NOTIFICATION` and transient audio focus, shut down after speaking; alerts persisted and re-armed on boot. Silent
  and Do Not Disturb mute the voice while the notification still appears. Known: speech may start a second or two late;
  MIUI needs "No restrictions" and Autostart; a recurring item is covered for its next occurrence only.
- Apps without start-time items (for example a habit or media log) mark V6 **N/A**. A "you have not logged in a while"
  reminder is a different feature, not V6; if an app has one it follows V0.4 (foreground, user-visible banner plus speech)
  and V0.8.

### V7 Settings and persistence
- Keys `voice_reminders_enabled` and `voice_reminders_lead` in the app's existing settings store. A lead outside the
  presets falls back to 10.

### V8 Tests and docs
- Unit tests in both languages for the parser, the matcher, the planner and the reminder-sync seam with a fake scheduler;
  widget tests for the settings section; run the **test vectors in `voice-vocabulary.json`** as data-driven tests.
- A manual device checklist `docs/design/voice-reminders-manual-test.md` (test voice, foreground, screen off, app swiped
  away, silent / Do Not Disturb, after reboot, Bulgarian with and without a Bulgarian voice, cancel on complete or delete,
  moved time, feature off, OEM battery restrictions off).

## Web apps (RecipesApp's React and Angular frontends)

V0.1 to V0.10 apply to web apps too; V1 to V8 are written for Android. A browser's `SpeechRecognition` normally sends
audio to a cloud service, which V0.1 forbids, so **web speech *input* is non-conformant until the owner decides
otherwise** (for example a native wrapper using the platform recognizer). Speech *output* through the browser's
`speechSynthesis` is on-device and may be used, following V0.2 (language from the UI), V0.4, V0.5, V0.6 and V2 (rate 0.48
maps to `utterance.rate`, which the browser scales differently, so set it by listening, not by copying the number).
Background reminders (V6) are N/A on the web.

## Domain vocabularies

An app may add a domain vocabulary (SportActivityTracker's exercise names, and its "done" / "next" / "skip" session
commands). It must be added to `voice-vocabulary.json` under `domains`, in EN and BG, mapping every phrase to one
canonical value, with test vectors, so the same word means the same thing in every app. Spelled-out numbers are not
parsed (digits only), in any language, until the owner changes this.

## Conformance

Each app's `CLAUDE.md` carries a "Voice" section: one line per capability V1 to V8 and rule V0.1 to V0.9 as
`Implemented` / `N/A (reason)` / `Gap (plan)`. Current state, from reading the specs and code on 2026-10-03:

| | ToDoApp | SportActivityTracker | LifeStyleBuddy |
|---|---|---|---|
| V0.1 platform only | Yes | **Gap:** Whisper model download | Yes (`flutter_tts`) |
| V0.2 UI language | Yes (EN, BG) | **Gap:** no UI localization; TTS fixed `en-US` | Gap: device default |
| V0.4 quiet by default | Yes | Yes | Yes |
| V0.5 stops on leave | Not specified | Not specified | Yes |
| V0.6 plain failure line | Silent on listen failure | Silent (by design) | Yes |
| V1 dictation | Yes | Partly (Whisper recorder) | N/A (non-goal) |
| V2 TTS, rate 0.48 | Yes | Gap: default rate, English only | Gap: device defaults |
| V3 quick add | Yes | Partly (reviewed form, digits-only) | N/A |
| V4 commands | Yes | Partly (EN only, session commands) | N/A |
| V5 briefing | Yes | Partly (recommendations read aloud) | Weekly review read aloud |
| V6 background reminders | Yes | Gap (foreground-only inactivity reminder) | N/A |

Assessed 2026-10-03 by reading each repo (packages, manifest, specs, docs):

| | LearningSkillsTracker | ExperiencesTracker | MediaLogTracker | HabitsReflectionTracker | RecipesApp |
|---|---|---|---|---|---|
| Stack | Flutter, Riverpod | Flutter, Riverpod | Flutter, Riverpod | Flutter, Riverpod | .NET API, React and Angular web |
| Voice today | None | None | None | None | None (one LLM-judge doc mentions it) |
| Speech or TTS packages | None | None | None | None | None |
| UI localization (EN/BG) | None | None | None | None | Not assessed |
| Android `RECORD_AUDIO` / `<queries>` | Absent | Absent | Absent | Absent | n/a (web) |
| V0.2 UI language | Gap, no localization | Gap | Gap | Gap | Gap |
| V1 to V8 | **Not started.** Optional per app, but anything added must conform. | Not started | Not started | Not started | Web profile, see above |
| Extra rule | | | | **V0.10 matters most:** mood and journal | Hands-busy cooking suits V2 (read steps aloud) |

Voice is **optional per app**: nothing here forces an app to add voice. The requirement binds what an app adds. An app
that adds none records "No voice, by choice" in its `CLAUDE.md`, so the matrix has no unknowns.

## What changed versus the ToDoApp prompt

1. Added V0.4 to V0.8 (quiet by default, speech stops, plain failure line, one recognizer, tone) from Sport's and
   LifeStyleBuddy's specs. ToDo needs V0.5 and V0.6 added.
2. The "short snackbar on listen failure" that the prompt left optional is now **required** (V0.6).
3. The save rule is now split by whether the data reaches the hub (Decision 1).
4. Whisper and downloaded models are explicitly non-conformant (Decision 2).
5. Vocabularies and spoken wording moved out of prose into `voice-vocabulary.json` with shared test vectors.
6. Conformance is a table each app maintains, instead of an instruction to paste.

## Open points (not decided; do not assume)

- Whether a voice-input language setting decoupled from the UI language is wanted (ToDo declined it; Sport's
  auto-detect shows the need exists). Needs the owner.
- Time-of-day parsing and spelled-out numbers ("twenty squats"): both are known gaps in every app.
- Word-boundary matching to replace substring matching (false positives such as a keyword inside another word).
  SportActivityTracker already ships a **Unicode-aware leading boundary** (`(?<![\p{L}\p{N}])` with `unicode: true`, which
  works for Cyrillic where Dart's `\b` does not) and still matches inflected forms ("benched", "rows"). ToDoApp's
  substring matching is the weaker of the two. Recommended: adopt Sport's leading boundary for V3/V4, then update the
  "accepted rough edges" in V3 and add vectors. Needs the owner, because it changes ToDo's shipped behaviour.
- SportActivityTracker's `sets` and `kg` number patterns are English-only, so "3 серии по 10 с 80 кг" does not parse. Needs
  BG forms added to its domain vocabulary, and its "done" / "next" / "skip" session commands need BG equivalents.
- Whether LifeStyleBuddy's own UI will be localized to BG; until then its read-aloud is English and V0.2 is a Gap.

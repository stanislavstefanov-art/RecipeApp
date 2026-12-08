# FL-4.1 Cooking timers

A follow-up to FL-4 (cooking mode). Phone-only: neither web app has timers.

## Behaviour
- A timer button next to the read-aloud and microphone buttons opens a sheet: 1, 5, 10, 15, 30, 45 minutes, or any whole number of minutes (1 to 600).
- When the step's text mentions a time ("simmer for 10 minutes", "печете 25 мин", "1.5 hours", "10-15 minutes" gives 15), a one-tap chip "Start 10 min timer" appears under the step. At most three, no repeats.
- Running timers show as chips with a countdown and an x to stop them. Several can run at once.
- When one runs out: three short vibrations and a line on screen; the chip turns red until dismissed. It is also spoken, but only when "read each step aloud" is on: the app stays quiet by default (voice requirement V0.4).
- Timers end by the clock (`endsAt`), not by counting ticks, so a screen that dozes cannot make them late; the cooking screen keeps the screen awake anyway.
- Timers live as long as the cooking screen. Leaving with one running asks first ("it stops if you leave").

## Not included
- No notification, so nothing rings once the app is closed or in the background. That needs a notification permission and a scheduler; left out on purpose.
- No voice command ("set a timer for ten minutes").

## Tests
`test/features/cooking/cooking_timers_test.dart`: time detection (English and Bulgarian, ranges, hours, seconds, non-times), the timer logic with a fake clock, and the screen (hint chip, preset and custom, finishing, leave confirm).

**Status:** the tests are written and compile (`flutter analyze` is clean) but have NOT been run: on 2026-12-08 `flutter_tester.exe` started being removed from the Flutter cache as soon as it is written (security software on the dev PC), so no Flutter test can run until that is allowed.

# FL-17 Home screen

Status: built and verified 2026-12-09 (519 Flutter tests, `flutter analyze` clean). Flutter only, no backend change.

## Why
Expenses, people, units and cooking stats were reachable only through Settings, and the recipe list carried icon buttons for plans, shopping and Settings. A home screen gives every area its own entry. The first version combined SportActivityTracker cards with HealthJournal rows; the owner then asked for something braver and picked the Plate.

## What
- `/` is the start screen. Every area is nested under it (`/recipes`, `/plans`, `/shopping`, `/expenses`, `/people`, `/cooking-stats`, `/units`, `/conflicts`, `/settings`), so the system back button returns home.
- **Layout "Plate"** (owner's pick, 2026-12-09, from four concepts on a design canvas): today's date, then one round plate cut into four coloured quarters: Recipes, Meal plans, Shopping, Statistics (the cooking stats; was "Cooked"), each shown as its icon and name only (owner, 2026-12-09: counts and hints were noise; the details are on each area's own screen).
- **Cook in the middle of the plate:** one meal planned today opens cooking mode directly; several open a sheet to choose (a recipe not on the phone cannot be cooked); none shows "Pick a recipe" and opens the recipe list (owner's call, 2026-12-09: the calendar/"nothing planned" version looked like a menu button).
- **The plate sits in the middle of the screen**, and the three less frequent areas fill three corners around it (owner's pick of concept 6, 2026-12-09): Expenses top right, People bottom left, Measurement units bottom right. Each corner runs from the screen edges up to a curve 12 px outside the plate; the cut-away part takes no taps. The date and sync status take the top-left corner. A screen shorter than the plate plus room for the corner words scrolls a little.
- One fixed colour and icon per area (`core/theme/area_style.dart`), the same in light and dark and in every colour theme, deep enough for white text (4.5:1).
- New recipe and import live only on the recipes screen, and suggest a plan only on the meal plans screen (owner's call, 2026-12-08): the home screen does not repeat them.
- Light or dark: a sun/moon button on the home bar flips it, and Settings has Phone / Light / Dark (`settings.themeMode`, default follows the phone). It is separate from the colour theme.
- Settings lost the four area tiles and the recipe list lost the plans, shopping and Settings buttons.

## Decisions
- Everything on the screen comes from the phone's database, so it has no loading or error state and works offline.
- The month total uses the currency with the most expenses this month, never a sum across currencies. Refused expenses are left out.
- No drag-to-reorder (Sport has it; four cards do not need it) and no bottom bar.
- Today's date comes from `homeClockProvider` so tests can pin it.

## Tests
`test/features/home/home_screen_test.dart`: month total (one month, none, mixed currencies), meals on a day (only that day, breakfast first, recipe present or not), the quarters and corners, a tap on a corner's cut-away part reaching the plate, the date, empty phone wording, the Cook button with no, one and several meals, every entry opens its route and back returns home, no overflow at 360 dp in Bulgarian with 1.3x text. The cooking-stats entry test moved off Settings.

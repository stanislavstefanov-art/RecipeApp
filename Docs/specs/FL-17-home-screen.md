# FL-17 Home screen

Status: built and verified 2026-12-08 (517 Flutter tests, `flutter analyze` clean). Flutter only, no backend change.

## Why
Expenses, people, units and cooking stats were reachable only through Settings, and the recipe list carried icon buttons for plans, shopping and Settings. A home screen gives every area its own entry. The design combines SportActivityTracker (big tinted cards) and HealthJournal (rows with a live hint).

## What
- `/` is the start screen. Every area is nested under it (`/recipes`, `/plans`, `/shopping`, `/expenses`, `/people`, `/cooking-stats`, `/units`, `/conflicts`, `/settings`), so the system back button returns home.
- **Today card** (only when a meal is planned today): each meal with a Cook button into cooking mode (disabled when the recipe is not on the phone), and a link to the shopping lists with the number of items left to buy.
- **Four cards:** Recipes, Meal plans, Shopping, Cooked (to cooking stats).
- **Rows:** Expenses (this month's total), People and households (count), Measurement units.
- One fixed colour and icon per area (`core/theme/area_style.dart`), the same in light and dark and in every colour theme.
- New recipe and import live only on the recipes screen, and suggest a plan only on the meal plans screen (owner's call, 2026-12-08): the home screen does not repeat them.
- Light or dark: a sun/moon button on the home bar flips it, and Settings has Phone / Light / Dark (`settings.themeMode`, default follows the phone). It is separate from the colour theme.
- Settings lost the four area tiles and the recipe list lost the plans, shopping and Settings buttons.

## Decisions
- Everything on the screen comes from the phone's database, so it has no loading or error state and works offline.
- The month total uses the currency with the most expenses this month, never a sum across currencies. Refused expenses are left out.
- No drag-to-reorder (Sport has it; four cards do not need it) and no bottom bar.
- Today's date comes from `homeClockProvider` so tests can pin it.

## Tests
`test/features/home/home_screen_test.dart`: month total (one month, none, mixed currencies), meals on a day (only that day, breakfast first, recipe present or not), the cards and rows, empty phone wording, the Today card and its Cook button, every entry opens its route and back returns home, no overflow at 360 dp in Bulgarian. The cooking-stats entry test moved off Settings.

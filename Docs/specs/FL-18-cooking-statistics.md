# FL-18 Cooking statistics

Status: built 2026-12-09 (Flutter only, no backend change, works offline from the local cooking log). The owner chose all four tabs from the mockups on the design canvas.

## Why
The statistics screen was one list of recipes with "N times" and the last date. It could not answer "what did I cook this month", "what have I stopped cooking" or "who cooks what".

## What
One screen, four tabs, one period picker in the red header.

- **Period:** week (Monday first), month, year or all time. ‹ › steps to the neighbouring period; the label opens a menu to change the kind. All time has no neighbours. The calendar tab always shows a month.
- **Overview:** times cooked (with "n more/fewer than before" against the period before), different recipes, servings, longest streak (and the streak running now, which may end yesterday so it does not read 0 every morning); bars by day / week of the month / month / year; a podium of the top three; a nudge for the best-liked recipe (4 stars or more, my rating first, else the average) not cooked for 60 days or more, which opens the recipe.
- **Ranking:** most cooked, forgotten (longest since last cooked, over everything), new (first cooked inside the period), best rated; filters for dish type, cuisine and who cooked (only the values that exist are offered); a bar and a pill per row; a tap opens the recipe.
- **Calendar:** a month grid shaded by how many times that day; today is open at first, a tap shows that day's entries (servings, who cooked); the pick is dropped when the month changes. Streak and "n of m days with cooking" as pills.
- **Breakdown:** donut by dish type with shares, bars for who cooked (entries with no recorded cook count as "Not recorded"), bars by weekday, cuisine pills.

## Decisions
- All numbers come from `CookingLogEntries` joined with the recipes on the phone (type, cuisine, rating). An entry whose recipe left the phone keeps its logged name but has no type, cuisine or rating, so it appears under "Not recorded" in the breakdown and is never a forgotten favourite.
- The maths is plain Dart in `logic/stats_logic.dart` (no database, no widgets) so it is unit-tested directly.
- Dates are local calendar days; "today" comes from `homeClockProvider` so tests can pin it.
- Not built from the mockups: the filter and share icons in the header (the ranking tab has its own filters; the LifeStyleBuddy export stays in Settings) and the "Cooked" button on the calendar (logging is done from a recipe).

## Tests
`test/features/cooking_log/logic/stats_logic_test.dart` (periods and shifting, summary and streaks, buckets, the four rankings and filters, forgotten favourite, breakdown, day grouping) and `test/features/cooking_log/cooking_stats_test.dart` (entries with recipe details; each tab on screen; moving and changing the period; sorts and filters; calendar picking; every tab fits 360 dp at 1.3x text in English and Bulgarian).

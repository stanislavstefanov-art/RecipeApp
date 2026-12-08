# FL-11 Cooking stats

**Parity:** the Angular app has a "Cooking" report tab (`GET /api/cooking-log/stats`): every recipe with how often it was cooked and when last. The phone only had the per-recipe history and the LifeStyleBuddy export.

## Decision
Computed on the phone from the local cooking log (already synced by FL-5), not from the endpoint. It works offline, is instant, and needs no backend change. The ordering and filtering mirror the server handler: most cooked first, then latest; recipes that are no longer there are left out; the recipe's current name is shown.

## Behaviour
- Settings, "Your data", "Cooking stats" opens `/cooking-stats`.
- One row per recipe: name, "Last cooked: <date>", "N times". Tapping opens the recipe.
- Loading, error and empty states are handled (empty text points at "I cooked this").
- Read-only: no outbox, no sync changes, no schema change.

## Tests
`test/features/cooking_log/cooking_stats_test.dart`: ordering and counts, current name and deleted recipes left out, empty log, the screen rows and tap-through, empty state, and the Settings entry.

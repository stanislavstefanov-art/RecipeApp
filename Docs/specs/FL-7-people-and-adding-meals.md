# FL-7 — People, households and adding meals to a plan (Flutter app + additive backend)

Puts the households and the people in them on the phone (read-only), which unlocks the thing FL-6 had to leave out:
**adding a meal to a meal plan offline**, assigned to the right people.

## Decisions taken without a gate (owner: "no stops for approvals")

- **One snapshot, no change tracking, no migration.** Households, their people and the product names are small and change
  rarely, so `GET /api/reference-data` returns all of it (scoped to the user's households) and the phone replaces its
  copy on every sync. A new `SyncResource` (`referenceData`) reports every id as live, so the engine's "missing locally"
  step never fires; the commit simply replaces the four tables in one transaction.
- **Read-only on the phone.** Creating or editing a household or person stays in the web app (it is rare, and a person's
  diet and health data deserve the larger screen). The phone shows households with their people and, on tap, diet,
  health concerns, date of birth and notes (localised labels for the two enums).
- **Products** are synced and stored (names only) so later features (voice add, pickers) can use them, but there is no
  product screen yet.
- **Adding a meal offline** (`addEntry` in the meal-plan queue): recipe (searchable list from the recipes already on the
  phone), day (default today), meal (breakfast / lunch / dinner / snack) and who eats it (everyone in the plan's household
  ticked by default; at least one). Scope is always "shared" and each person's recipe is the same recipe; **variations,
  per-person recipes and portion multipliers are not offered** (they stay in the web app, and FL-7.1 if wanted).
- **Same rule as the server, checked first.** A person can have only one meal per day and meal type. The phone checks that
  before queueing (it keeps who eats each meal in a new `personIds` column) and says "Someone already has a meal at that
  time" without queueing anything; if the server still refuses (someone added one meanwhile) the add is parked with the
  server's reason (409) on the plans screen until dismissed.
- **Client id.** `POST /api/meal-plans/{id}/entries` accepts an optional `id`; replaying it is a no-op **even though the
  slot is now taken** (without the check order change, the duplicate-slot rule would have turned a harmless replay into a
  conflict).

## Backend (additive, no migration)

| Change | Detail |
|---|---|
| `GET /api/reference-data` | `{serverTime, households:[{id,name,personIds}], persons:[{id,name,dietaryPreferences,healthConcerns,notes,dateOfBirth,gender}], products:[{id,name}]}`. Reuses the existing household/person/product repositories. |
| `MealPlan.AddRecipe(…, entryId)` + request/command `Id` | client id for the meal; replay = no-op. |

## Flutter

- Drift schema v6: `RefHouseholds`, `RefPersons`, `RefHouseholdPersons`, `RefProducts`, and `MealPlanEntries.personIds`.
  **Upgrade path fixed by a test:** a database older than v5 gets `meal_plan_entries` (already containing the column) from
  the v5 step, so adding the column again crashed with "duplicate column"; it is now added only when upgrading from v5.
- `lib/features/people/` (tables, DTO, repository + sync resource, screen, providers) and
  `lib/features/meal_plans/widgets/ask_meal.dart`. Settings → "Your data" → People and households (`/people`); a "+" on a
  plan opens the add-meal dialog.
- **Bug found by the tests:** the add-meal dialog first took the recipes from `recipeListProvider` with `.read`, but
  nothing on that screen watches it, so on a phone it would still have been loading and the recipe list empty. It now
  reads the recipes straight from the repository.
- Strings (including the diet and health labels) in English and Bulgarian.

## Verification

- Backend: 214 non-Docker tests pass (reference-data handler, client-id replay vs the duplicate-slot rule).
  `ReferenceDataEndpointTests` runs in CI after merge.
- Real API (mock mode): the snapshot returns 2 households, 5 people with diet/health codes and 21 products; adding a meal
  with a client id is 204 and a replay (new idempotency key) is 204 with exactly one entry; the same slot and people under
  another id is 409.
- Flutter: `flutter analyze` clean; 360 tests pass (17 new, plus a v5→v6 upgrade test).
- **Not yet done:** on-device check.

## Manual device checklist
1. Settings → People and households: the web app's households and people appear; tap a person for details. Airplane mode:
   still there.
2. Meal plan → "+": pick a recipe, a day, a meal, untick one person → Save. It shows at once; Sync now: the web app has it
   with the same people.
3. Add a second meal for the same person, day and meal type: "Someone already has a meal at that time".
4. In airplane mode add two meals, reopen the app, reconnect, Sync now: both arrive once.

## Non-goals
Editing people or households, variations and per-person recipes, portion multipliers, a product screen, creating plans on
the phone (needs a household picker and names: FL-6.2), AI suggestions (FL-9).

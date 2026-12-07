# FL-6.2: create meal plans on the phone

The web app can create a meal plan. On the phone it works offline, like every other edit.

## Backend (additive, no migration)

- `POST /api/meal-plans` accepts an optional client-chosen `id`. The same id arriving twice is a no-op that returns the
  existing plan (replay-safe); an id already used by a plan of another household answers 409 `MealPlan.IdInUse`.
- The handler now also checks that the caller is a member of the household (it only checked that the household
  existed). `MealPlan` takes an optional id in its constructor.

## Phone

- Plans list: a + button asks for a name and creates the plan in the first household known to the phone (the phone
  already assumes one household for recipes). The plan opens at once, empty; meals are added with the existing
  add-a-meal flow. No household known yet: "Sync once ..." instead.
- Queued as a `createPlan` command before any `addEntry` for the same plan (the outbox sends in order). A plan not yet
  sent is never treated as "deleted on the server" and a pull does not remove it. Deleting a plan that was never sent
  drops its queued create and meals, leaving one delete (a 404 on it counts as done).

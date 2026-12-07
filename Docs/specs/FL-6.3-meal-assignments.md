# FL-6.3: edit what each person eats at a planned meal

Parity with the web app's "Edit assignment" on a meal plan. On a planned meal, the menu gets **Edit portions and notes**:
pick whose meal (skipped when one person), then change the recipe they eat, the portion multiplier (> 0) and notes.

- **Offline**: the change shows at once and is queued as one `updateAssignment` command per edit; it is sent with
  `PUT /api/meal-plans/{plan}/entries/{entry}/assignments`, which replaces the whole assignment, so a replay is harmless.
  A 404 (the meal was removed meanwhile) counts as done; other refusals are parked like every meal plan edit.
- **Variations** are not editable on the phone (recipe variations are not synced). The current variation is kept when the
  recipe stays the same and dropped when the recipe changes, because it would not belong to the new recipe.
- **Server (additive, no migration)**: each assignment in `GET /api/meal-plans/sync` now also carries `assignedRecipeId`,
  `assignedRecipeName`, `recipeVariationId` and `notes`, so the phone knows what it is editing.
- **Phone storage**: schema v8 adds `assignments` (JSON) to the planned meals; older rows read as an empty list until the
  next pull, and the menu item is hidden for them.

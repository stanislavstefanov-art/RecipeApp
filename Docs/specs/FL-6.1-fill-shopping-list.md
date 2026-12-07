# FL-6.1 / FL-3.1: fill a shopping list from a recipe or a meal plan

The web app can add a recipe's ingredients, or a whole meal plan's, to a shopping list. The server works out the
amounts and merges duplicates, so this is **online only** (not queued).

- Shopping list screen: an "Add from a recipe or plan" button. A dialog picks a recipe or a meal plan (from the phone's
  own copy).
- On Add: sync first (so the server knows this list and any pending edits), call
  `POST /api/shopping-lists/{list}/recipes/{recipe}` or `POST /api/meal-plans/{plan}/shopping-lists/{list}`, then sync
  again so the merged list arrives. Confirmation: "Added to the list."
- Offline or server asleep: one plain line, nothing queued, nothing changed.
- No backend change. A list or plan that exists only on the phone is sent by the first sync; if that cannot happen the
  server answers not found and the line says so.

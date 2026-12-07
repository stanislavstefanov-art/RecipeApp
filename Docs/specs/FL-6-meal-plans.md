# FL-6 — Meal plans (Flutter app + additive backend)

View a household's meal plans on the phone, offline, and make the small edits that make sense without persons on the
phone. Builds on the FL-2/FL-3/FL-5 sync design.

## Scope decision (taken without a gate; owner: "no stops for approvals")

Meal plans are the most tangled aggregate: every meal carries per-person assignments (person, assigned recipe, variation,
portion multiplier). Adding a meal, changing an assignment, suggesting or generating a plan all need **persons**, which
arrive on the phone in FL-7. So FL-6 delivers what is useful and safe now and defers the rest:

| In FL-6 | Deferred |
|---|---|
| Plans list; a plan's meals grouped by day (today marked), meal type, recipe, who eats; tap a meal → its recipe | Create a plan, add a meal, change an assignment (need persons: FL-7) |
| **Offline**: remove a meal, swap two meals' slots, delete a plan | Suggest / accept AI plans (FL-9), generate a shopping list from a plan (online, needs a target list choice: FL-6.1) |

## Offline edits and their semantics

- Own queue (`MealPlanOutboxCommands`), no conflict screen: `removeEntry`, `swapEntries`, `deletePlan`.
- **Remove / delete are idempotent**: a 404 means someone already did it, so the command is dropped as done.
- **Swap is a state-dependent action**: the server swaps whatever slots the two meals hold *when the command arrives*. If
  someone moved one of them meanwhile, the result is still "those two meals exchanged slots" (last writer wins, stated so
  here). If either meal no longer exists, the swap is refused (404), parked with the reason on the plans screen and
  dismissable; only that plan's later commands wait.
- Deleting a plan drops its other queued edits and queues one delete. A pull never overwrites or resurrects a plan that
  has queued edits (same rule as recipes and shopping).
- Locally a swap exchanges `plannedDate` and `mealType` exactly like `MealPlan.SwapEntries`.

## Backend (additive)

| Change | Detail |
|---|---|
| `MealPlan.UpdatedAt` | Stamped by `MealPlanSyncFieldsStamper` on any change to the plan, an entry or a person assignment (child-only changes such as a swap or a removal bump the plan). Migration `AddMealPlanUpdatedAt` (default `SYSDATETIMEOFFSET()`, index). |
| `GET /api/meal-plans/sync?changedSince=&ids=` | `{serverTime, items:[{id,name,householdId,updatedAt,entries:[{id,recipeId,recipeName,saladRecipeName,plannedDate,mealType,scope,assignments:[{personId,personName,portionMultiplier}]}]}], liveIds}`, household-scoped; recipe and person names resolved server-side in two batched queries. Same validation as the other syncs. |
| `IMealPlanSyncReader` | Separate read interface (existing fakes keep compiling). |
| **Bug fix found by the wire check** | Removing or swapping a meal that does not exist answered **500** (an `InvalidOperationException` escaped the handler). It is now **404** (`MealPlanEntry.NotFound`), which a replayed offline removal needs. |

Deploy: apply `AddMealPlanUpdatedAt` to Azure SQL after merge (the CI deploy applies it at startup; verify with the dry-run
script).

## Flutter

- Drift schema v5: `MealPlans`, `MealPlanEntries`, `MealPlanOutboxCommands`.
- `lib/features/meal_plans/`: `data/` (tables, repository, queue + sender + pusher, sync resource), `api/`, `providers/`,
  `screens/` (`/plans`, `/plans/:id`). Calendar icon on the recipe list opens the plans.
- A fourth `SyncResource` (`mealPlans`, own watermark), a fourth pusher, and the "oldest pending edit" rule covers all four
  queues. The change stream has its own SQL text (drift shares streams by SQL, see FL-5).
- Strings in English and Bulgarian.

## Verification

- Backend: 208 non-Docker tests pass (stamping incl. child-only changes, sync handler/validator, 404 for missing entries).
  `MealPlansSyncEndpointTests` runs in CI after merge.
- Real API (mock mode): sync returns the seeded plan with recipe and person names (0 of 7 meals without a name); a swap
  appears in an incremental sync and the exchanged slots match; swap back 204; remove → 204; delete → 204 then 404; deleted
  plan leaves `liveIds`. (The repeated remove returned 500 before the fix above.)
- Flutter: `flutter analyze` clean; 343 tests pass (26 new).
- **Not yet done:** on-device check.

## Manual device checklist
1. Calendar icon → the plan made in the web app is there (today marked, people shown). Airplane mode: still opens.
2. Remove a meal, swap two meals, then Sync now: the web app shows the same.
3. Delete a plan in airplane mode, reopen the app (still gone), reconnect and sync: gone in the web app.
4. Remove a meal in the web app, then swap it from the phone: after sync the swap is shown as refused with Dismiss.

## Non-goals
Creating/filling plans on the phone (FL-7), AI suggestions (FL-9), shopping list generation (FL-6.1), assignment editing.

# FL-2 — Flutter: Offline Recipe Editing (outbox, idempotency, field-level conflicts)

Builds on FL-1 (`Docs/specs/FL-1-flutter-foundation.md`). Same sync philosophy: command outbox replayed through the
existing endpoints, "ride an existing wake" scheduling, deletes never queued.

## Decisions (owner, this session)

1. **Offline-created ids are client-supplied GUIDs.** Backend accepts an optional `Id` on create-recipe, add-ingredient
   and add-step. No temp ids, no remapping.
2. **Conflicts are precise (field level).** An overwriting edit conflicts only if *that* field/item changed on the
   server since the user's edit baseline. Adds and ratings never conflict.
3. Approach A: keep the existing endpoints; add optional fields (client `Id`, `expected…` values) and a generic
   `Idempotency-Key` middleware. Web apps send none of them and behave as today.

## Decisions taken without a gate (owner said "no stops for approvals")

- **Scope cut → FL-2.1:** image upload and the online-only deletes (recipe, ingredient, step, rating) are *not* in
  FL-2. FL-2 is: create recipe, rename, set type/origin/difficulty/meals-per-cook/seasonality/suitable-meal-types,
  add/update ingredient, add/update/move step, rate. Deletes stay online-only and arrive in FL-2.1 with image upload.
- **Plan is task-level** (`Docs/Plans/FL-2-offline-recipe-editing.md`), not full-code like FL-1; code is written test-first
  during execution.
- **Household for a new recipe:** `RecipeDto` gains `householdId` (additive). A new recipe uses the household of
  the user's most common local recipe household; with no local recipe yet, "New recipe" is disabled with a "sync
  first" hint. A household picker arrives with FL-7.
- Idempotency records kept **30 days**, purged inside normal requests (no timer job). Client side: a command first sent
  more than 30 days ago and still unacknowledged is parked as `stale`, never retried blindly.
- Branch `feat/fl-2-offline-editing` is stacked on `feat/fl-1-flutter-foundation` (FL-1 PR #2 unmerged); PR base is the
  FL-1 branch and retargets to `main` when FL-1 merges.

---

## Backend (all additive)

### Client ids
- `CreateRecipeRequest/Command`, `AddIngredientToRecipeRequest/Command`, `AddStepToRecipeRequest/Command` get an
  optional `Guid? Id`.
- Domain: `new Recipe(name, householdId, RecipeId? id = null)`, `AddIngredient(name, qty, unit, RecipeIngredientId? id = null)`,
  `AddStep(instruction, RecipeStepId? id = null)`.
- **Create recipe with an id that already exists:** if that recipe is visible to the user (member of its household) →
  success with the same `{id}` and no change (retry-safe); otherwise `409 Recipe.IdInUse`. A bad household stays 403.
- **Add ingredient/step with an id already in this recipe:** success, no duplicate (retry-safe). Id used by another
  recipe → the database key violation is avoided by checking first: `409 Ingredient.IdInUse` / `Step.IdInUse`.

### Field-level conflicts
Overwriting commands gain optional `expected…` values (request records and commands):

| Command | New optional fields |
|---|---|
| Rename (`PUT /{id}`) | `ExpectedName` |
| Update ingredient | `ExpectedName`, `ExpectedQuantity`, `ExpectedUnit` |
| Update step | `ExpectedInstruction` |
| Set type / origin / meals-per-cook / seasonality | `ExpectedValue` (int) |
| Set difficulty | `ExpectedDifficultyLevel` (int?) + `HasExpectedDifficulty` flag |
| Set suitable meal types | `ExpectedMealTypes` (list) |

Rule (shared helper `ConflictCheck`):
1. If the current value already equals the requested value → success, no change (a retry after a lost response).
2. Else if `expected` was sent and differs from the current value → `409 Recipe.Conflict` (ErrorOr `Conflict`, existing
   mapping gives 409 with `code`).
3. Else apply.
Missing recipe/ingredient/step stays 404. Move step is relative → protected by the idempotency key, not by expected
values. Rating stays an upsert (already retry-safe).

### Idempotency
- `IIdempotencyStore` (Application/Abstractions) with `TryGetAsync(userId, key, method, path)` and
  `SaveAsync(...)`; EF implementation in Infrastructure; table `IdempotencyRecords`
  (`UserId, Key` PK, `Method, Path, StatusCode, ResponseBody, CreatedAt`), migration `AddIdempotencyRecords`.
- `IdempotencyMiddleware` (Api): only for `POST` with an `Idempotency-Key` header and an authenticated user. Hit with
  the same method+path → replay stored status/body; hit with a different method/path → `422`. Miss → run, and when
  the response is 2xx store it. Records older than 30 days are deleted (batch of up to 100) on each save.
- No header → untouched behaviour.

### Sync payload
`RecipeDto` gains `HouseholdId` (via `RecipeDtoMapper`), so the app learns the household.

---

## Flutter

### Data
- Drift schema v2: `Recipes.householdId` (nullable text) with a `from1To2` migration; new table `OutboxCommands`
  (`id` autoincrement = replay order, `type`, `recipeId`, `payload` JSON, `idempotencyKey`, `status`
  `pending|conflict|rejected|stale`, `errorCode`, `errorMessage`, `serverSnapshot` JSON?, `createdAt`, `firstSentAt`).
- Command types: `createRecipe`, `rename`, `setType`, `setOrigin`, `setDifficulty`, `setMealsPerCook`,
  `setSeasonality`, `setSuitableMealTypes`, `addIngredient`, `updateIngredient`, `addStep`, `updateStep`, `moveStep`,
  `rate`.

### Editing = local apply + enqueue, in one transaction
`RecipeEditor` (one method per edit) writes the optimistic change to drift and appends/merges the outbox command.
- **Expected values** are captured from the *server baseline*, i.e. the value before the first pending edit of that
  field, not the value after earlier offline edits.
- **Coalescing:** a new edit for the same (recipe, target field/item) merges into the existing `pending` command
  (keeps its `expected`, replaces the new value). Updates to an item whose `addIngredient`/`addStep`/`createRecipe`
  is still pending are folded into that command's payload. This avoids false conflicts from A→B→C chains.
- Moving a step up/down offline reorders locally and queues `moveStep` (not coalesced; each has its own key).

### Pull must not clobber pending edits
`applyPull` skips any recipe that has outbox commands (any status); it is refreshed after its queue drains.
`liveIds` deletions still apply (a recipe deleted on the server turns pending commands for it into `rejected`
"no longer exists").

### Replay (push) — extends `SyncEngine`
Order of a run: **push, then pull** (one wake window).
- Commands go strictly by `id`; a parked command (`conflict|rejected|stale`) blocks later commands **for the same
  recipe only**.
- Each replays through its existing endpoint with `Idempotency-Key` (POSTs) and `expected…`/`Id` fields.
- 2xx → delete. `409` → `conflict` + store `serverSnapshot` (fetch that recipe by id); `400/404/422` → `rejected` with
  the server message; `401` → stop, `signInNeeded`, outbox intact; network/`503` → stop and back off as in FL-1
  (`503 Retry-After` honoured); first send time recorded in `firstSentAt`.
- **When pushes run (ride an existing wake):** on app open/resume if the pull interval has passed **or** the oldest
  pending command is older than 6 h; pull-to-refresh and "Sync now" always; after an edit, a 2-minute (foreground)
  debounce triggers a push **only if the server was reached within the last 45 minutes**, otherwise the change waits.
  Never on a background timer.

### UI
- **Recipe list:** "New recipe" button (name, type, origin, difficulty) → creates locally, opens it. Rows show a small
  "waiting to sync" icon when the recipe has pending commands and a warning icon on conflict/rejected.
- **Recipe detail (edit mode):** rename, attribute pickers, add/edit ingredient (dialog), add/edit/move steps, tap-to-rate.
  Delete/image are not shown (FL-2.1).
- **Sync status line:** "N changes waiting" when the outbox is non-empty, "needs attention" when something is parked.
- **Conflicts screen** (`/conflicts`, reachable from the status line and the warning icon): per parked command shows
  *Your change* vs *Server now* (from `serverSnapshot`). Actions: **Keep mine** (re-queue with `expected` = server's
  current value), **Keep server** (drop the command and apply the snapshot locally), **Discard** for rejected/stale.
  Resolving unblocks the recipe's later commands.
- All new strings in `app_en.arb`/`app_bg.arb` (parity test enforces).

---

## Testing

Backend (xUnit/FluentAssertions/NSubstitute, `{Method}_{Scenario}_{ExpectedResult}`): domain id tests; handler tests for
create/add with ids (new, retry, id in use, household denied) and every conflict rule (equal → no-op, expected
mismatch → 409, no expected → applies, missing → 404); `ConflictCheck` unit tests; idempotency store + middleware
tests (replay, different path 422, no header untouched, purge); migration generated; Testcontainers endpoint tests
(run in CI; Docker is not installed locally); local mock-mode smoke test.

Flutter: outbox repository (enqueue, coalesce, expected capture, ordering, per-recipe blocking); `RecipeEditor` per
command (local row + command); replay adapter per command (request path/body/headers) with a fake client; push engine
(success, 409 → conflict + snapshot, 404/400 → rejected, 401, network backoff, 503 Retry-After, stale 30 days,
blocking only same recipe, push-then-pull order, schedule rules incl. 45-min rule and 6 h stale outbox); pull skip for
pending recipes; conflict resolution (keep mine / keep server / discard); widget tests (new recipe, edit flows,
status line counts, conflicts screen); ARB parity.

Gates: `flutter analyze`, `flutter test`, `dotnet build`, `dotnet test --filter Category!=Docker`, architecture rules
by hand (new handlers use repositories, new commands have validators, `IIdempotencyStore` not the DbContext in
Application).

## Deploy checklist (owner)
Apply migration `AddIdempotencyRecords` to Azure SQL (FL-1's `AddRecipeSyncFields` first).

## Non-goals (FL-2)
Image upload and deletes (FL-2.1); variations; AI features (FL-9); shopping lists/meal plans (FL-3/6); household picker (FL-7).

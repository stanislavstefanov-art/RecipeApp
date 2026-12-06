# FL-2 Offline Recipe Editing — Implementation Plan (task level)

Spec: `Docs/specs/FL-2-offline-recipe-editing.md`. Test-first throughout; one commit per task. Branch
`feat/fl-2-offline-editing` (stacked on FL-1). Unlike FL-1's plan this lists tasks, files and test cases, not full
code (the owner asked not to stop for gates; code is written during execution).

> Note: B3/B4 originally said "coalesce"; the built design **chains** edits instead (each edit's expected value is the
> previous queued edit's value). See the spec's "Editing" section.

## Part A — Backend

- [x] **A1 Domain ids.** `Recipe(name, householdId, id?)`, `AddIngredient(..., id?)`, `AddStep(..., id?)`; adding an
  existing id in the same recipe is a no-op returning the existing child. Tests in `Recipes.Domain.Tests/Entities/RecipeTests.cs`.
- [x] **A2 Handlers with client ids.** CreateRecipe/AddIngredient/AddStep commands+requests+endpoints get `Id`;
  create: existing visible → same id, other household → `Recipe.IdInUse` 409; add: id used by another recipe → 409.
  Tests: `CreateRecipeHandlerTests`, `AddIngredientToRecipeHandlerTests`, `AddStepToRecipeHandlerTests`.
- [x] **A3 `ConflictCheck` helper + overwrite commands.** `Recipes.Application/Common/ConflictCheck.cs`
  (`Evaluate<T>(current, requested, expected, hasExpected)` → `NoOp | Apply | Conflict`). Wire rename, update
  ingredient, update step, set type/origin/difficulty/meals-per-cook/seasonality/suitable-meal-types (commands, endpoint
  request records, handlers). Tests per handler: equal→no-op, mismatch→409, no expected→applies, missing→404.
- [x] **A4 Idempotency.** `IIdempotencyStore`, `IdempotencyRecord` entity + config + `DbSet`, `IdempotencyStore`
  (Infrastructure), `IdempotencyMiddleware` (Api) registered after auth, migration `AddIdempotencyRecords`.
  Tests: store (save/get/purge older than 30 days), middleware (replay, 422 on other path, no header passthrough,
  non-2xx not stored).
- [x] **A5 `householdId` in `RecipeDto`** (+mapper, sync DTO test).
- [x] **A6 Integration tests** (Testcontainers; run in CI): create with client id twice → one recipe; rename with stale
  expected → 409; move step twice with the same key → moved once.
- [x] **A7 Mock-mode smoke test** of the above through HTTP.

## Part B — Flutter (`FrontendFlutter/`)

- [x] **B1 Schema v2.** `Recipes.householdId`, `OutboxCommands` table, drift migration `from1To2`; regenerate; tests
  open a v1 → v2 database (`drift_dev` schema steps or manual `addColumn` test).
- [x] **B2 DTO/repo householdId**; `applyPull` skips recipes with outbox commands; `householdIdForNewRecipe()`.
- [x] **B3 `OutboxRepository`**: enqueue, merge(coalesce), list, markParked(status, error, snapshot), delete,
  `pendingCount`, `parkedCount`, per-recipe flags stream. Tests incl. ordering and coalescing rules.
- [x] **B4 `RecipeEditor`**: all 14 command types = optimistic local update + enqueue in one transaction; expected
  values from server baseline; folding into pending adds. Tests per type.
- [x] **B5 `ApiClient`**: `putJson`, headers on `postJson`; add `uuid`; id generator.
- [x] **B6 Replay adapters + `OutboxPusher`**: command→HTTP mapping, outcome handling (2xx/409/4xx/401/network/503),
  snapshot fetch on 409, stale-30-day rule, same-recipe blocking. Tests with fake client.
- [x] **B7 Engine integration**: push-then-pull in `SyncEngine.run`; schedule rules (`stale outbox ≥ 6 h`, 45-min
  edit-push rule, manual always); `SyncMeta` additions as needed; edit-debounce controller (2 min, foreground).
- [x] **B8 Conflict resolution logic** (`ConflictResolver`: keepMine / keepServer / discard) + tests.
- [x] **B9 UI**: New recipe screen; detail edit mode (rename, attributes, ingredients, steps, rating); list badges;
  status line counts; Conflicts screen + route; ARB keys en/bg. Widget tests.
- [x] **B10 Docs & gates**: README/CLAUDE.md notes, spec verification note, full test runs, APK build, PR
  against the FL-1 branch.

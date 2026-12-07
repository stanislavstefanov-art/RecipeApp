# FL-1 — Flutter Android App: Foundation, Sync Pull, Recipes Read-Only

## Summary

Add a third frontend, an offline-first Flutter Android app in `/FrontendFlutter`, consuming the existing .NET API.
FL-1 is the first of ten phases (see "Roadmap"). It delivers the project scaffold, bg/en localization, local
sign-in, a per-user local database (drift), the **pull** half of the sync engine, and recipes **read-only**
(list, search, detail) that work fully offline.

Backend changes are **additive only**: two new columns on `Recipe`, a `SaveChanges` interceptor, and one new
query slice `GET /api/recipes/sync`. Existing endpoints and both web frontends are unaffected.

No AI integration in this phase.

---

## Goals

- `/FrontendFlutter` builds and runs on an Android emulator against the local mock-mode API.
- Sign in / register with email and password; JWT stored securely; one local database per user.
- Recipes list, search (by name and by ingredient) and detail are readable with no connectivity once pulled.
- Sync pulls only what changed since the last successful pull, removes recipes deleted elsewhere, and keeps
  Azure SQL wake-ups low ("ride an existing wake", see "Sync schedule").
- UI in Bulgarian (default) and English, chosen in the app's Settings, not from the device language.

## Non-goals (FL-1)

- Any write from the app (create/edit/delete/rate). Comes in FL-2 together with the outbox and idempotency.
- Shopping lists, meal plans, cooking log, households, persons, expenses, admin, AI features (later phases).
- Voice (FL-4).
- Microsoft Entra sign-in (FL-10). Button hidden.
- iOS. Background sync on a timer (deliberately never, see "Sync schedule").
- Sharing source code with the React or Angular apps.

---

## Roadmap (all phases; each is its own spec → plan → implementation)

| # | Sub-project | Backend additions (additive only) |
|---|---|---|
| **FL-1** | Foundation, sign-in, drift, sync pull, recipes read-only | `UpdatedAt` + `Version` on `Recipe`; `GET /api/recipes/sync` |
| FL-2 | Recipe editing offline (outbox), ratings, image upload (online-only), conflict UI | `IdempotencyMiddleware` + `IdempotencyRecords` table; `If-Match` → 409 on recipe updates |
| FL-3 | Shopping lists offline (add, purchase/pending, add from recipe, **voice add** moved here from FL-4) | sync fields + sync query for shopping lists |
| FL-4 | Voice and cooking mode (read steps aloud, next/back/repeat, dictation, keep screen awake) — see `FL-4-cooking-mode-and-voice.md` | none |
| FL-5 | Cooking log + LifeStyleBuddy export | sync fields for cooking log |
| FL-6 | Meal plans (view, edit entries, swap, assignments, generate shopping list) | sync fields for meal plans |
| FL-7 | Households, persons, units, products | sync fields per resource |
| FL-8 | Expenses (offline create, monthly report, receipt photo extraction online) | sync fields for expenses |
| FL-9 | Online-only AI (import text/URL/jury, critique, nutrition, scale, substitutions, variations, meal-plan suggest + workflow, batch analyze) | none |
| FL-10 | Admin views; Entra SSO via `flutter_appauth` | Entra redirect URI (owner action in Azure) |

Rules across all phases: deletes always require connectivity (never queued); AI calls are online-only with a clear
"needs connection" state; every screen handles loading, error and empty; every string in bg and en; enum labels via
translation keys.

---

## Sync architecture (all phases; FL-1 implements the pull side)

Chosen approach: **command outbox over existing endpoints + `changedSince` pulls** (not a dedicated record-sync API,
which would bypass the command handlers and validators).

### Reads and pull (FL-1)

- Screens read only from drift through Riverpod stream providers; they never call the API directly.
- The engine calls `GET /api/recipes/sync?changedSince=<watermark>`. The response contains:
  - `serverTime` — the new **watermark** (server clock, never the phone's).
  - `items` — full `RecipeDto` for every recipe changed after the watermark → upserted into drift.
  - `liveIds` — ids of every recipe the user can currently see. Local recipes not in `liveIds` are deleted
    locally (this replaces backend tombstones). Ids in `liveIds` unknown locally (e.g. after joining a household)
    are fetched with `?ids=` in the same run.
- First sync (no watermark) omits `changedSince` and receives everything.
- The watermark is stored only after the whole pull (including the `ids=` follow-up) committed to drift.

### Writes (FL-2 onward, recorded here so FL-1 does not paint into a corner)

- A user action writes to drift immediately and appends an `OutboxCommand` (type, JSON payload, idempotency key,
  expected version, user id, created/first-sent timestamps).
- Offline creates use `tmp-<uuid>` ids, remapped to server ids (in drift rows and queued commands) when the create
  is acknowledged.
- Replay is strictly ordered, with `Idempotency-Key` on every POST and `If-Match: <version>` on updates.
  2xx → remove; 409 → park as conflict (later commands for the same aggregate wait; user picks *Keep mine* or
  *Keep server*); 400/422 → park as rejected with the error shown; 401 → stop, keep outbox, ask to sign in;
  503/network → back off. Nothing is dropped silently.
- Idempotency records are kept **30 days**, purged opportunistically inside normal requests (never by a timer job,
  which would wake the database). A command first sent more than 30 days ago and still unacknowledged is parked for
  the user to keep or discard, never retried blindly.

### Sync schedule ("ride an existing wake")

Azure SQL serverless is billed per wake window (the database stays up until its auto-pause delay passes), so the
number of wakes matters, not the number of requests.

- **On app open/resume:** one combined run (push then pull) only if due — last successful sync older than the
  **pull interval** (default **6 h**, setting 1–24 h), or (FL-2+) the oldest queued change older than 6 h.
- **After an edit (FL-2+):** push (2-min debounce) only if the server was reached in the last **45 min**; otherwise
  keep queued.
- **Pull-to-refresh and Settings → Sync now:** always run immediately.
- **Never** on a background timer.
- Failure back-off: 15 min, then 1 h, then the normal interval. `503` with `Retry-After` = database waking; retry
  quietly after the indicated delay. One run at a time.
- A status line shows e.g. "Synced 2 h ago" / "Sign in needed" / "Sync failed — will retry".

### Engine shape

Pure Dart over ports — `SyncApi`, `LocalStore`, `SyncStateStore` (watermark, last attempt/success, back-off), and a
clock — so it is unit-tested with fakes and no Flutter. Modeled on SportActivityTracker's
`mobile/lib/features/sync/logic/sync_ports.dart` and `sync_engine.dart` (pattern only; no code shared across repos
is required, copying and adapting is fine).

---

## Backend changes (FL-1)

### Domain: `Recipe`

Add two properties maintained by infrastructure (not by callers):

```
UpdatedAt   DateTimeOffset   // UTC, last change to the recipe or anything inside it
Version     int              // starts at 1, +1 on every saved change to the aggregate
```

`Version` is an **app-managed integer**, not SQL `rowversion`: the EF in-memory provider used in local mock mode
cannot generate `rowversion`, and the integer works identically on in-memory and SQL Server.

### Infrastructure

- `RecipeSyncFieldsInterceptor : SaveChangesInterceptor` — for every `Recipe` that is Added/Modified, or whose owned
  `RecipeIngredient`, `RecipeStep`, `RecipeRating`, `RecipeVariation` or `RecipeVariationIngredientOverride` is
  Added/Modified/Deleted, set `UpdatedAt = now (UTC)` and increment `Version` once per `SaveChanges`. New recipes
  start at `Version = 1`. Uses an injected `TimeProvider` for testability.
- EF configuration in `Persistence/Configurations/RecipeConfiguration.cs`: map both columns explicitly; index on
  `UpdatedAt`.
- Migration `AddRecipeSyncFields`: `UpdatedAt` non-null with default = migration time (`SYSUTCDATETIME()`) for
  existing rows; `Version` non-null default `1`. No other data changes. **The owner applies it to Azure SQL.**

### Application: new slice `Recipes/SyncRecipes/`

- `SyncRecipesQuery(DateTimeOffset? ChangedSince, IReadOnlyList<Guid>? Ids) : IRequest<ErrorOr<RecipeSyncDto>>`
- `SyncRecipesValidator` — `ChangedSince` not in the future (allow 5 min clock skew); `Ids` at most 200 entries.
- `SyncRecipesHandler` — scope = `ICurrentUser.GetHouseholdIdsAsync` exactly like `ListRecipesHandler`.
  `items`: no parameters → all visible recipes; `ChangedSince` only → visible recipes with `UpdatedAt > ChangedSince`;
  `Ids` only → just those visible recipes; both → union; `liveIds` = ids of all visible recipes; `serverTime` = `TimeProvider` now, captured **before** querying (so
  a change committed during the query is picked up next time rather than lost).
- `RecipeSyncDto(DateTimeOffset ServerTime, IReadOnlyList<RecipeDto> Items, IReadOnlyList<Guid> LiveIds)`.
- `RecipeDto` gains `UpdatedAt` and `Version` (appended; web apps ignore unknown fields). The mapping from
  `Recipe` to `RecipeDto` currently inlined in `GetRecipeHandler` is extracted to one shared mapper so
  `GetRecipe` and `SyncRecipes` cannot drift.
- Repository: add the queries needed to `IRecipeRepository` (no `IRecipesDbContext` in Application — architecture
  rule 1).

### Api

`GET /api/recipes/sync?changedSince=<ISO-8601>&ids=<guid>&ids=<guid>` in `RecipesEndpoints.cs`, requires auth,
delegates to MediatR. No route clash with `/{id:guid}` (`sync` is not a guid); placed next to the list endpoint.

Existing `GET /api/recipes` and all other endpoints are unchanged.

---

## Flutter app (FL-1)

### Stack (aligned with DietAssistant and SportActivityTracker)

Flutter, Dart `^3.12`, `flutter_riverpod ^3` (`Notifier`/`AsyncNotifier`/stream providers), `go_router`, `dio`,
`drift` + `drift_flutter`, `flutter_secure_storage`, `flutter_localizations` + `intl` (ARB, `generate: true`),
`cached_network_image` for offline recipe images, `shared_preferences` for non-secret settings.
Tests: `flutter_test`, `mocktail`. No Whisper, no `record`, no MSAL.

### Structure

```
FrontendFlutter/
  lib/
    main.dart, app.dart
    core/
      api/        api_client.dart (dio, base URL, bearer, error mapping), api_exceptions.dart
      auth/       token_storage.dart, auth_repository.dart, auth_providers.dart
      db/         app_database.dart (drift, opened per user: recipes_<userId>.sqlite)
      sync/       sync_ports.dart, sync_engine.dart, sync_schedule.dart, sync_providers.dart,
                  sync_status_line.dart (widget)
      l10n/       app_bg.arb, app_en.arb (converted from Frontend/src/locales/{bg,en}.json key structure)
      settings/   settings_repository.dart (language, pull interval)
      theme/
      routing/    router.dart (go_router, auth redirect)
    features/
      auth/       screens/login_screen.dart, register_screen.dart
      recipes/    data/ (drift tables: recipes, ingredients, steps, ratings, meal types; recipes_repository.dart,
                  recipes_sync_source.dart), api/recipes_sync_api.dart, providers/, screens/
                  (recipe_list_screen.dart, recipe_detail_screen.dart), widgets/
      settings/   screens/settings_screen.dart
  test/  (mirrors lib/)
```

### Screens

- **Login / Register** — email + password forms matching the web apps' validation messages; register then log in.
  "Sign in with Microsoft" hidden.
- **Recipe list** — reads drift; search box filters by name and by ingredient name locally; rows show image
  (disk-cached), name, average stars + count, recipe type, origin; pull-to-refresh runs a sync; loading (first
  sync with empty DB), error (first sync failed and DB empty, with Retry), empty ("No recipes yet") states; the sync
  status line at the top.
- **Recipe detail** — ingredients (name, quantity, unit), steps in order, difficulty, type, origin, seasonality,
  appropriate meal types, meals per cook, average rating, individual ratings, my rating. Not-found state when the
  recipe was removed by a sync while open.
- **Settings** — language (bg/en, default bg), pull interval (1–24 h, default 6), sync status, "Sync now", log out.

Enum labels via ARB keys mirroring `enums.*` (e.g. `enums.recipeType.<value>`), never a static label map.
Dates and numbers formatted with the app language's locale.

### Auth

- `POST /api/auth/login` / `register` → JWT stored in `flutter_secure_storage`; user id read from `sub`.
- Each user gets their own database file; switching accounts never mixes data.
- Start-up with a stored token opens straight into the app and shows local data even if the token has expired or the
  device is offline. A 401 during sync sets the status to "Sign in needed" and offers the login screen; local data
  stays.
- Log out clears the token and returns to login; the local database file is kept (FL-2 adds the
  "you have unsynced changes" warning).

### Errors

- Backend error codes mapped via the `errors.*` ARB keys; unknown messages show the raw server text.
- Network/server failures never block reading local data; they only update the sync status line and back-off.

### Dev configuration

- `--dart-define=API_BASE_URL=...`; default in debug `http://10.0.2.2:5106` (emulator → host `localhost:5106`).
- Debug builds allow cleartext HTTP (debug-only network security config); release builds HTTPS only.
- A documented launch profile binding the API to `0.0.0.0:5106` for a physical device on the LAN.

---

## Testing

### Backend (xUnit + FluentAssertions + NSubstitute; naming `{Method}_{Scenario}_{ExpectedResult}`)

- `RecipeSyncFieldsInterceptorTests`: new recipe → Version 1; rename → Version+1 and UpdatedAt bumped; add/update/
  remove ingredient, step, rating → root bumped; two changes in one SaveChanges → +1 only; unrelated entity → no bump.
- `SyncRecipesHandlerTests`: null `ChangedSince` → all visible; changed-only filtering; `Ids` union; `LiveIds`
  respects household scope; other households' recipes never returned.
- `SyncRecipesValidatorTests`: future `ChangedSince` beyond skew → invalid; > 200 ids → invalid.
- Integration (WebApplicationFactory + SQL Server TestContainers): `GET /api/recipes/sync` round trip; migration
  applies on a database with existing recipes and keeps them.
- Existing tests stay green; existing endpoints' responses unchanged except the two appended `RecipeDto` fields.

### Flutter

- Sync engine (pure Dart, fakes): first sync stores everything + watermark; incremental upsert; deletion via
  `liveIds`; unknown `liveIds` fetched via `ids=`; watermark not advanced on partial failure; 401 →
  sign-in-needed, nothing deleted; 503 + `Retry-After` honoured; schedule: not due inside interval, due after,
  manual always runs; one run at a time.
- drift repository tests on an in-memory database (upsert replaces children; delete cascades; search by
  name/ingredient).
- Widget tests: list loading/error/empty/data; detail data and not-found; login validation; settings.
- ARB parity test: every key in `app_bg.arb` exists in `app_en.arb` and vice versa.
- Gates: `flutter analyze` clean, `flutter test` green, `dotnet build` + `dotnet test` green,
  `/architecture-check` clean.
- Manual: emulator against local mock-mode API — log in as `demo@local`, pull, airplane mode, browse/search/detail,
  edit a recipe in the React app, back online, pull-to-refresh shows the change, delete a recipe on the web → gone
  after refresh.

---

## Deploy checklist (owner)

- Apply migration `AddRecipeSyncFields` to Azure SQL.
- No new Azure resources; no secrets in `/FrontendFlutter`.

## Documentation

- `CLAUDE.md`: add `/FrontendFlutter` to repository structure and commands; note the Flutter app is a third,
  independent frontend.
- ADR `Docs/adr/0003-flutter-android-frontend.md`: why a third frontend (native voice input, offline-first, Android
  features), and the sync approach decision.

---

## Verification note (2026-12-06)

Ran:
- `dotnet build Backend/Recipes.sln` — succeeded. `dotnet test Backend/Recipes.sln --filter "Category!=Docker"` — 105 passed
  (34 domain, 71 application), including the new stamping, `SyncRecipes` handler and validator tests.
- Smoke test of `GET /api/recipes/sync` against the local mock-mode API: full pull (version 1), empty incremental pull,
  incremental pull after adding an ingredient (version 2, ingredient present), `ids=` pull, future `changedSince` → 400,
  deleted recipe absent from `liveIds`.
- `flutter analyze` — no issues. `flutter test` — 67 passed (sync engine/schedule, drift repository and state store,
  search, DTOs, API errors, session, settings, status text, error messages, ARB parity, auth/list/detail/settings screens).
- `flutter build apk --debug` — succeeded.

Not run (and why):
- `RecipesSyncEndpointTests` (Testcontainers) — Docker is not installed on this machine. It compiles; run it in CI.
- Manual emulator/device checklist — not run; no emulator is configured, and a physical phone was connected but was not
  touched. See `FrontendFlutter/README.md` for the steps.
- `npm run build` for `Frontend` — `node_modules` is not installed here. The web apps only receive two appended
  `RecipeDto` fields.
- `/architecture-check` was done by hand (see the plan, Task 24): the new slice uses `IRecipeSyncReader`, not
  `IRecipesDbContext`; it has a validator; no AI use. Pre-existing `IRecipesDbContext` references in the Users and Auth
  handlers are untouched.

Deviations from this spec are listed at the top of `Docs/Plans/FL-1-flutter-foundation.md`.

Known gap found while smoke-testing: an empty `changedSince=` query value returns 500 instead of 400 (the .NET binder
throws before validation). The Flutter client never sends it.

## Deploy checklist (owner)

- Apply migration `AddRecipeSyncFields` to Azure SQL.

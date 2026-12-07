# FL-5 — Cooking log and LifeStyleBuddy export (Flutter app + additive backend)

"I cooked this", offline, with the history on each recipe, and the on-demand export file that LifeStyleBuddy imports
(`Docs/exchange-format/ACTIVITY-EXCHANGE-FORMAT.md`). Builds on the FL-2/FL-3 sync design.

## Decisions taken without a gate (owner: "no stops for approvals")

- **No migration.** A cooking-log entry is only ever created or deleted, never edited, so its creation time is the only
  change signal and deletions come from `liveIds`. `GET /api/cooking-log/sync?changedSince=&ids=` returns the *signed-in
  user's* entries (the log is per user, not per household) as `{serverTime, items, liveIds}`; the pull's "unknown ids →
  fetch by id" step also catches anything committed during a read.
- **Client ids.** `POST /api/cooking-log` accepts an optional `id` (the phone's own); replaying it returns the same entry
  without adding another; an id that belongs to someone else's entry (or another recipe) is a 409.
- **Cooked date may be one day ahead of UTC.** The old rule rejected "tomorrow", which a phone just past local midnight in
  Bulgaria would hit; a 400 there would park the entry as refused. Two days ahead is still refused.
- **Own queue, no conflicts** (third copy of the shopping design, deliberately small): log, delete. A 404 on a delete means
  already gone; any other refusal is parked with the reason, shown on that entry in the recipe's history (warning icon,
  Dismiss), and blocks only that entry.
- **Where it is offered.** A recipe's "Cooking history" section (button "I cooked this" + last 20 entries with a waiting /
  refused marker, delete) and **Finish** on the last step of cooking mode, which asks "I cooked this?" (servings default
  to two portions per cook, date today and changeable but never in the future, optional note; "Not now" logs nothing).
- **Preparers (persons) are not on the phone yet** (FL-7); the log is created without them and the server fields stay.
- **Export is online, on demand, one way.** Settings → "Your data" → "Export to LifeStyleBuddy": the server builds the
  file, the phone saves it and opens the system share sheet (the owner moves it to LifeStyleBuddy). Re-importing the same
  file double-counts, which the screen says. An empty history shares nothing and says so.

## Export mapping (stated here as the exchange format requires)

`GET /api/cooking-log/export/lifestylebuddy[?from=&to=]` returns a JSON array, one event per entry, oldest first:

| Field | Value |
|---|---|
| `timestamp` | the cooked date at a **fixed instant: 12:00:00.000Z** (an entry has a date, not a time; noon UTC is the same calendar day for anyone from UTC-11 to UTC+11, whereas midnight would shift the day for half the world) |
| `category` | `"cooking"` |
| `attribute` | `"INT"` (cooking is skill-building, per the format's own guidance) |
| `title` | the recipe name (`"Cooked a meal"` if the recipe was deleted: a blank title would reject the whole file) |
| `attributes` | `{ "servings": n }` (kept by the format, does not affect scoring) |

Notes and who prepared it stay in RecipesApp. `points` is omitted (LifeStyleBuddy recomputes it). `from` after `to` is a 400.

## Flutter

- Drift schema v4: `CookingLogEntries`, `CookingLogOutboxCommands` (upgrade covered by the migration test path).
- `lib/features/cooking_log/`: `data/` (tables, repository, queue + sender + pusher, sync resource, export service),
  `api/`, `providers/`, `widgets/` (the dialog, the history section).
- A third `SyncResource` (`cookingLog`, own watermark) and a third pusher in the engine; the "oldest pending edit" rule
  considers all three queues.
- **Fixed on the way (affected `main`):** the three "something changed" streams (recipes, shopping, cooking log) all used
  the literal SQL `SELECT 1`. drift shares one watch stream per SQL text, so with two features alive at once the later one
  silently reacted only to the first one's tables (the recipe screen's history did not refresh after logging; shopping
  lists would have had the same problem next to a live recipe screen). Each now has its own query text, with a regression
  test that keeps recipe and cooking-log streams alive together.
- `share_plus` for the share sheet; strings in English and Bulgarian.

## Verification

- Backend: 199 non-Docker tests pass (client-id replay and conflict, validator tolerance, sync handler incl. other users'
  ids, export mapping/filter/order/blank-title, empty array). `CookingLogSyncEndpointTests` runs in CI after merge.
- Real-API check (local mock mode): create + replay (201, 201), a tomorrow-dated entry accepted, entry in the full sync with
  the recipe name, empty incremental sync, export of 11 events with **0 format violations**, `from > to` → 400, delete →
  204 then 404, deleted entry leaves `liveIds`.
- Flutter: `flutter analyze` clean; 317 tests pass.
- **Not yet done:** on-device check, and a real import of the exported file into LifeStyleBuddy.

## Manual device checklist
1. Recipe → Cooking history → "I cooked this" with servings 3, yesterday's date and a note: it shows "Waiting to sync".
   Sync now: the marker clears; the web app shows the same entry.
2. Cooking mode → last step → Finish → Log it: the snackbar confirms; the entry is in the recipe's history.
3. Airplane mode: log and delete entries, reopen the app, reconnect, Sync now: web app matches.
4. Settings → Export to LifeStyleBuddy: pick LifeStyleBuddy (or Files) in the share sheet; import the file there and check
   the events (cooking, INT, titles are recipe names).

## Non-goals
Editing an entry, preparers (FL-7), statistics screens (the stats endpoint exists), automatic push to the ActivityHub
(a separate designed feature: `SYNC-PROTOCOL.md`).

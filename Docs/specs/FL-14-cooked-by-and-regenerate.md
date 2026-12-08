# FL-14 "Cooked by" on the cooking log, and regenerate the shopping list from a plan

Both found by comparing every endpoint the web apps call with what the phone calls.

## A. Fill from a meal plan uses the regenerate route
- **Web:** both apps call `POST /api/meal-plans/{plan}/shopping-lists/{list}/regenerate`. The Angular code says why: it first removes what this plan added earlier (and its bought lines), then adds them again, so running it twice never doubles quantities; manual items and other plans' items stay.
- **Phone before:** called the plain `POST .../shopping-lists/{list}` (an additive merge), so a second tap doubled the quantities.
- **Now:** `HttpListFillApi.addMealPlan` calls the regenerate route (it also works on an empty list). Checked against the local API: two runs, 37 lines both times.

## B. Who cooked it
- **Web:** the "I cooked this" form lists the people and pre-ticks the one the signed-in user is linked to (`personId` from `GET /api/user/me`); the history shows who cooked each entry. The log request takes `preparedByPersonIds`.
- **Backend (additive):** `CookingLogSyncEntryDto` gets a trailing `PreparedByPersonIds` (default null, so older callers are unaffected); the sync handler fills it. One unit test.
- **Phone:**
  - `cooking_log_entries.prepared_by` (comma-separated ids, default empty); schema v9, added by `from < 9` only when the table already exists (`from >= 4`).
  - The dialog shows one chip per person on the phone; the user's own person is ticked by default.
  - The ids are queued in the log command (`null` when nobody is ticked) and posted with it.
  - A pull stores them; the history shows "By Elena, Milo" (names looked up from the people on the phone; a person no longer there is left out).
  - **Default person:** `CachedUserPersonLookup` reads `/api/user/me` and remembers the answer per user on the device. With an answer remembered it is returned at once and refreshed in the background; the very first time it waits at most 2 s, then gives no default. Offline it uses what it remembered.
- Old entries logged before this have nobody recorded.

## Tests
`test/features/cooking_log/prepared_by_test.dart` (data, default-person lookup, dialog and history), `test/features/shopping/list_fill_api_test.dart`, the v8 migration test, and `Sync_ReturnsWhoPreparedEachEntry` on the backend. Two existing migration tests got a cooking-log table in their old-database fixture, because a real v5 or v7 database has one.

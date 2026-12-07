# FL-3 — Offline shopping lists (Flutter app + additive backend)

The shop is where there is no signal, so shopping is the most offline-sensitive feature. After FL-3 the phone can
create a list, add items, tick things off and remove them with no connection, and everything syncs on the next wake.
Builds on the FL-1/FL-2 sync design (pull by `changedSince` with `liveIds`, idempotent replay of a command outbox).

## Decisions taken without a gate (owner: "no stops for approvals")

- **No conflicts, so a second, simpler queue.** Recipe edits overwrite a value someone else may have changed, so they
  carry `expected…` values and can 409. Shopping edits are *states that converge*: bought / not bought, removed,
  added. Two people ticking the same item is not a conflict. So shopping gets its own outbox table
  (`ShoppingOutboxCommands`) with no conflict status and no conflict screen; the recipe outbox is untouched.
- **A command is accepted, already done, or refused.** 2xx = accepted. 404 on a purchase, removal or list delete =
  already done (someone else did it), command dropped. Any other 4xx = refused: parked with the server's reason,
  shown on the lists screen until the owner taps Dismiss, and it blocks later commands *for the same list only*.
  5xx, 401 and no network are retried later, exactly like recipes.
- **Client ids.** `POST /api/shopping-lists` and `POST .../items/manual` accept an optional `id`; the phone's own list
  id is the server's id. Replaying the same request is a no-op (and the `Idempotency-Key` middleware from FL-2 covers
  the response). An id that belongs to someone else's list/item is a 409, never an overwrite.
- **Merging matches the server.** Adding "Milk 1 l" to a list that already has "Milk 2 l" makes "3 l" on the phone
  immediately, because the server merges the same product and unit; the queued request carries a fresh id that is never
  materialised, so nothing diverges.
- **Last writer wins, no `Version`.** Only `UpdatedAt` is added to `ShoppingLists` (additive migration
  `AddShoppingListUpdatedAt`, default `SYSDATETIMEOFFSET()`); it is stamped when the list *or any item* changes.
- **Same pull rules as recipes.** A list with queued edits is neither overwritten nor removed by a pull; a list
  created offline is hidden from "deleted on the server" detection; after its queue drains the list is refetched.
- **Out of scope here (still online-only):** "add a recipe's ingredients to a list" and "mark bought with an expense"
  (needs the expenses feature, FL-8). Both keep working in the web apps. Adding a recipe to a list offline needs the
  ingredient-to-product resolution the server does; candidate **FL-3.1**.
- **Voice add to a shopping list** (moved here from FL-4) is a small follow-up on top of this once FL-4 is merged:
  the voice step would pre-fill the add-item dialog, never save by itself (local-only data, so saving with an
  undo is allowed by the voice requirements, but the dialog route is safer for a first version).

## Backend (additive only)

| Change | Detail |
|---|---|
| `ShoppingList.UpdatedAt` | Stamped by `ShoppingListSyncFieldsStamper` on any change to the list or its items (including child-only changes such as ticking an item). Migration `AddShoppingListUpdatedAt`. |
| `GET /api/shopping-lists/sync?changedSince=&ids=` | `{serverTime, items:[{id,name,householdId,updatedAt,items:[…]}], liveIds}` scoped to the caller's households. Same validation as the recipe sync (no future watermark, ≤ 200 ids). |
| Client ids | `CreateShoppingListCommand.Id`, `AddManualItemToShoppingListCommand.ItemId` (optional). `ShoppingList(…, id)`, `AddItem(…, itemId)`; a replayed add is a no-op. |
| Read side | New `IShoppingListSyncReader` (separate from `IShoppingListRepository` so existing fakes keep compiling). |

Deploy: apply `AddShoppingListUpdatedAt` to Azure SQL (the API applies migrations at startup; the owner delegated this
to the assistant, done after merge and a green CI run).

## Flutter

- Drift schema v3: `ShoppingLists`, `ShoppingItems`, `ShoppingOutboxCommands`. Upgrade from v1/v2 is covered by the
  migration test.
- `lib/features/shopping/`: `data/` (tables, repository, outbox + HTTP sender + pusher, sync resource), `api/`,
  `providers/`, `screens/` (`/shopping` lists, `/shopping/:id` list).
- Engine: a second `SyncResource` (`shoppingLists`, own watermark); `PushResult` gains `drainedListIds`; the provider
  composes the recipe and shopping pushers and the "oldest pending edit" for the 6 h rule.
- Every edit changes the database and queues its command in one transaction. The 2-minute edit debounce
  (`EditSyncScheduler`) is reused, so a shopping edit follows the same "ride an existing wake" schedule as recipes.
- UI: cart icon on the recipe list → lists screen (open/total counts, pull to refresh, FAB new list, refused-change
  banner). List screen: tick = bought (struck through, sorted below), × or swipe = remove, FAB add item (name, quantity,
  unit), delete list with a confirmation. "N changes waiting" line.
- Strings in EN and BG.

## Verification

- Backend: 186 non-Docker tests pass (domain client-id behaviour, stamping incl. child-only changes, sync handler and
  validator, create/add replay and id-collision handlers). `ShoppingListsSyncEndpointTests` (Testcontainers) runs in CI.
- Wire check against the real local API in mock mode: login, full sync, create + replayed create, add + replayed add
  (one line, quantity 2), purchase visible in an incremental sync, repeat removal and repeat delete answer 404 (the
  app treats that as done), deleted list leaves `liveIds`.
- Flutter: `flutter analyze` clean; 211 tests pass (repository, pusher, sync resource, screens, migration).
- **Not yet done:** on-device check on the phone (airplane-mode shopping trip), and applying the migration to Azure.

## Manual device checklist
1. Cart icon → lists screen. Create a list, add three items, tick one. All with the USB tunnel / network off.
2. Kill and reopen the app: everything is still there, "3 changes waiting" style line shown.
3. Network back, Settings → Sync now: the list appears in the web app with the same items; ticked item bought.
4. In the web app tick another item and delete one; Sync now on the phone: both changes arrive.
5. Delete a list on the web app while the phone has an unsent item for it: the item is shown as refused with a reason
   and Dismiss removes it.

## Non-goals
Recipe-to-list expansion offline (FL-3.1), purchase-with-expense (FL-8), meal-plan-generated lists (FL-6),
notes editing, reordering.

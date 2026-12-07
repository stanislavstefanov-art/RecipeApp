# FL-2.1 — Offline deletes and recipe photos (Flutter app)

The two things FL-2 deliberately left out (see its "scope cut"): deleting recipes, ingredients, steps and your own
rating, and adding or removing a recipe photo. No backend change: every endpoint already exists.

## Decisions taken without a gate (owner: "no stops for approvals")

- **Deletes work offline.** They go through the same recipe outbox as every other edit, as four new command types
  (`deleteRecipe`, `removeIngredient`, `removeStep`, `deleteRating`, appended to the enum; stored names never change).
- **They cannot conflict.** The server answers a delete with 204, or 404 when it is already gone. A 404 on any of
  these four means "someone else already did it": the command is dropped as done, not parked. Any other 4xx is parked
  like a rejected edit (shown on the conflicts screen, Discard puts the server's version back). 5xx / 401 / offline are
  retried later like everything else.
- **Cleaning up the queue.** Deleting a recipe that only exists on the phone (create never sent) forgets it entirely and
  queues nothing. Deleting a recipe the server knows drops its other queued edits (they would edit something that is
  going away) and queues one delete. Removing an ingredient or step drops its unsent *update* commands so a possible
  conflict cannot block the removal. Removing my rating drops an unsent rating. Removing a step renumbers the rest
  1..n locally exactly as the server does.
- **A pull never resurrects a deleted recipe.** A recipe with a queued delete still counts as "has queued edits", so the
  pull skips it until the delete is sent (existing FL-2 rule, no change needed).
- **Photos are online-only** (a photo is large and has no offline value): add, change and remove call the server first,
  then update the local row. Offline gives one plain line ("Photos need a connection…"). A recipe that exists only on
  the phone asks to sync first and does not even open the camera.
- **Photos are scaled on the phone** (max 1600 px, quality 85) because the server rejects anything over 5 MB; only JPEG,
  PNG and WebP are ever sent (anything else is sent as JPEG, which is what the camera makes).
- **No new permissions.** `image_picker` uses the system photo picker and the camera app's intent.

## UI

- Recipe screen: trash icon in the top bar (asks first, then returns to the list), a trash icon on every ingredient and
  step, a "Remove my rating" button while you have rated, and an "Add photo / Change photo / Remove photo" row above the
  photo (a bottom sheet offers camera or gallery).
- Strings in English and Bulgarian.

## Verification

- `flutter analyze` clean; 261 tests pass (editor deletes incl. offline-only recipes and renumbering, pusher 404 rule,
  HTTP sender endpoints, delete UI, photo UI with a fake picker and service).
- Real-API check (local mock mode): multipart upload accepted (200 with `imageUrl`), wrong content type refused (400),
  image delete 204, and every delete returns 204 first and 404 the second time.
- Debug APK builds with `image_picker`.
- **Not yet done:** on-device check (camera and gallery on the Redmi, MIUI permission quirks).

## Manual device checklist
1. Open a recipe → trash on an ingredient and a step: gone at once. Sync now: the web app shows the same.
2. Delete a recipe in airplane mode, reopen the app (still gone), reconnect, Sync now: gone in the web app too.
3. Photo: Add photo → gallery, then camera; the photo shows. Remove photo. In airplane mode the plain line appears.
4. Create a recipe in airplane mode, tap Add photo: it asks to sync first.

## Non-goals
Offline photos, cropping/editing, multiple photos, undo for deletes (a delete the owner regrets before syncing can be
undone only by re-creating; candidate for a later "undo" snackbar).

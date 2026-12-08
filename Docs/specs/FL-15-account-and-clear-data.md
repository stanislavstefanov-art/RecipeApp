# FL-15 Account tile and "Clear all my data"

**Parity:** the Angular user menu shows who is signed in and has "Clear all data" (`DELETE /api/user/data`, with a confirm). The phone showed neither.

## Behaviour
- Settings starts with an account tile: display name and email, from the saved session.
- "Your data" has a red "Clear all my data". It asks with the web's warning (all recipes, people, households, meal plans, shopping lists and expenses, permanent). Only the red "Delete everything" button sends the request.
- On success the app runs a manual sync, which empties the phone's copy too (the server then reports nothing live), and says so.
- Offline (or the server asleep) it shows one plain error line; nothing is deleted and no sync runs. It is never queued: a destructive action must not wait in a queue and fire later.
- The account itself stays (same as the web).

## Known limit
Edits still waiting in the queue for things that are now gone are not removed by this; they are refused by the server the next time and show up under Conflicts, where they can be dismissed (the same path as any other refused edit).

## Tests
`test/features/settings/account_data_test.dart`: the route, the account tile, ask first then delete then sync, cancel, and the offline case.

Not run against any real server by me: it deletes data, so it has only been exercised with a fake.

# FL-7.1: create and manage households and people on the phone

Parity with the web app's Households and Persons pages. The People screen (Settings > People and households) gains:

- **New household** (button on the screen): asks for a name.
- **Add person** (per household): name, date of birth and gender (both required by the server), diet, health concerns, notes.
- **Add an existing person** (per household): picks someone from another household who is not in this one yet.
- **Delete household** and **delete person**, each after a confirmation. The server does not delete a household's meal plans, lists or people with it; they simply stop being reachable, and the confirmation says so.

## Rules

- **Online only**, like the AI features and filling a shopping list. These are rare set-up actions and a household or
  person id is needed by meal plans, so there is no queue: a tap sends the request, and offline or with the server asleep
  one plain error line is shown and nothing changes.
- After a successful call the app runs a sync, which re-reads households and people from the server, so the screen shows
  the server's answer.
- No editing of a person: the server has no update endpoint (the web app cannot either).

## Server (security, no migration)

Deleting a household, adding a person to a household and deleting a person did not check that the caller belongs to the
household. They now do; for someone else's household or person the answer is the same "not found" as for a missing one.
Creating a person already checked membership.

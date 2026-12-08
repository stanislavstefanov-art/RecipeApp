# FL-12 Measurement units

**Parity:** the Angular app has Settings, Units: list, add (name and short name) and delete (with a confirm), on `GET/POST /api/units` and `DELETE /api/units/{id}`. The phone had no way to manage units.

## Decisions
- **Online only.** The unit list is shared by every user on the server and has no per-user data, so it is not synced into the phone's database or queued; it follows the same rule as households and people (FL-7.1): a tap sends the request, offline shows one error line.
- The list is read again each time the screen opens (`autoDispose`), so it is never stale.
- A refused add (for example a short name that already exists, a 409) shows the server's message and keeps what was typed.
- No backend change. Unit names are shown as the server stores them (the web translates a few known abbreviations; the phone does not).
- The recipe form keeps its free-text unit field; this feature only manages the shared list.

## Behaviour
Settings, "Your data", "Measurement units" opens `/units`: an add form (name, short name; Add is off until both are filled), then the list with a delete button per unit that asks first.

## Tests
`test/features/units/units_test.dart`: routes used by the API class, list, add (trimmed, clears the fields), delete with confirm and cancel, offline error and retry, refused add keeps the input. The Settings tile is not covered by a test.

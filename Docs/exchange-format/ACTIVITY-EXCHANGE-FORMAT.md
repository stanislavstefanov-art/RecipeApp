# Activity Exchange Format (v1)

**Status:** Describes what LifeStyleBuddy's `data-import` feature actually accepts today —
`lib/core/data_import.dart`, verified against source on 2026-09-12. This is not an aspirational
design; every rule below is a rule that file enforces right now. If LifeStyleBuddy's importer ever
changes, this document is wrong until it's updated to match — never the other way around.

## Purpose

LifeStyleBuddy is becoming an **aggregator**, not the only place activity gets logged. Rich,
domain-specific apps — a cooking app with recipes and photos, a sport tracker with GPS routes, a
books app, a travel app, a social-events app — each own their own rich data and their own UI.
LifeStyleBuddy's job is to be the one place that rolls all of it up into a single character sheet:
streaks, levels, milestones, weekly review, nudges.

This document defines the one thing that has to be agreed between "a rich app" and LifeStyleBuddy:
the shape of the file a rich app hands over when it exports a user's activity history. Everything
about *how* an activity happened — the recipe, the photo, the route, the itinerary — stays in the app
that owns it. What crosses the boundary is a thin summary: when it happened, roughly what kind of
thing it was, and how much of it there was.

## Who this is for

- **A source app** (cooking, sport, books, travel, social, or anything else) building its own
  "export to LifeStyleBuddy" feature. Read the whole document; it's short.
- **LifeStyleBuddy itself**, as the reference for what `data-import` must keep accepting. If a future
  LifeStyleBuddy feature changes this contract, every source app depending on it needs to know.

This is a **file exchange**, not an API and not a live sync. A source app produces a file; the user
moves it to their device (the same share-sheet-and-file-picker flow `data-export`/`data-import`
already use); LifeStyleBuddy reads it once, on request. There is no push, no webhook, no polling.

## The Format

A file is a single JSON array of event objects. An empty array (`[]`) is valid and imports cleanly —
it is not an error.

```json
[
  {
    "timestamp": "2026-06-15T09:30:00.000Z",
    "category": "running",
    "attribute": "STR",
    "title": "Morning 10k",
    "attributes": { "distance_km": 10, "duration_min": 52 },
    "points": 15
  }
]
```

### Fields

| Field | Type | Required | Rule |
|---|---|---|---|
| `timestamp` | string | **Yes** | Must parse as ISO 8601 (`DateTime.parse` in Dart). UTC, with a trailing `Z`, is what LifeStyleBuddy's own exporter produces (`event.timestamp.toIso8601String()` on a UTC `DateTime`) and is what you should produce too. A timestamp that fails to parse rejects the whole file. |
| `category` | string | No | Free text. If absent or empty, LifeStyleBuddy fills in a default from `attribute` (see the table below). If present, use a short, lowercase, human-readable word — `"cycling"`, `"cooking"`, `"museum"` — not an internal ID. LifeStyleBuddy does not need to recognise it; an unrecognised category is displayed as-is rather than rejected. |
| `attribute` | string | **Yes** | One of exactly `STR`, `INT`, `CHA`, `EXP` (case-insensitive). Anything else rejects the whole file. See "Choosing an attribute" below — this is the one field every source app has to make a real decision about. |
| `title` | string | **Yes** | Non-empty after trimming whitespace. A blank or missing title rejects the whole file. This is what the user sees on their timeline — make it something a human wrote or would recognise, not an internal identifier. |
| `attributes` | object | No | Free-form metadata. Absent or `{}` means "no extra detail," which is fine — the event still scores base points. If present, it must be a JSON **object** — a JSON array or a string here rejects the whole file. See "Metadata fields" below for which keys affect scoring, and note that keys LifeStyleBuddy doesn't recognise are still stored, not stripped. |
| `points` | number | No | **Read by nothing.** Include it or don't — LifeStyleBuddy always recomputes the real score itself from `attributes`, the same way it does for its own directly-logged events. Never trust a score a foreign app hands you; a source app's own `points` value (if it includes one, e.g. for its own display) can disagree with what shows up in LifeStyleBuddy, and that is expected, not a bug. |

### Validation is whole-file, all-or-nothing

LifeStyleBuddy validates every row before writing anything. If **any** row fails **any** rule, the
entire import is rejected and nothing is written — not the good rows, none of them. There is no
partial import.

The error message names the first bad row, 1-indexed to match how a person would count entries by
eye: `"row 14: not a valid attribute code"`. A source app doesn't need to reproduce this exact
wording, but should assume LifeStyleBuddy will not explain more than "which row, what kind of
problem" — validate your own output before writing the file, since a rejected import gives the user
one sentence, not a diff.

### Choosing an attribute

LifeStyleBuddy's four attributes are its own vocabulary, not yours — every activity your app knows
about needs to be mapped onto one of these four. There is no fifth attribute and no way to add one
without changing LifeStyleBuddy itself.

| Attribute | Means | Recommended for |
|---|---|---|
| `STR` | Strength & Movement | Sport activity: cycling, running, workouts, any physical exercise |
| `INT` | Intellect & Education | Books/reading, courses, focused study, **cooking** (already how LifeStyleBuddy's own `technique-library` categorises it — cooking is skill-building, not a workout) |
| `CHA` | Social & Community | Social events, meeting friends, community activities |
| `EXP` | Exploration & Travel | Travel, trips, visiting somewhere new |

If your app's domain genuinely spans more than one of these (a cycling *club ride* is both `STR` and
arguably `CHA`), pick the one that's most true of *this specific logged event*, the same way
LifeStyleBuddy's own category catalogue puts each category under exactly one attribute rather than
letting one category split its points across two.

### Metadata fields (`attributes`)

Three keys currently affect scoring. Anything else you put in `attributes` is **stored, not
stripped** — it survives the round trip even though it doesn't change the number today, which means
you can start including domain-specific detail now (`elevation_m`, `avg_heart_rate`, `isbn`) for your
own possible future use without waiting for LifeStyleBuddy to recognise it.

| Key | Unit | Bonus rate | Cap |
|---|---|---|---|
| `duration_min` | minutes | +1 point per 15 min | 6 points from this field |
| `distance_km` | kilometres | +1 point per 2 km | 6 points from this field |
| `pages` | pages | +1 point per 25 pages | 6 points from this field |

Every event scores a base of **10 points**, plus the sum of whichever bonus fields apply, capped at
**10 bonus points total** regardless of how many fields are present. A value that isn't a finite,
non-negative number is silently treated as 0 bonus for that field — it does not reject the row. A
partial unit is not rounded up: 14 minutes contributes nothing, 15 contributes 1.

### A full worked example

```json
[
  {
    "timestamp": "2026-06-01T18:00:00.000Z",
    "category": "cooking",
    "attribute": "INT",
    "title": "Tried a new pad thai recipe",
    "attributes": { "duration_min": 45 }
  },
  {
    "timestamp": "2026-06-03T07:15:00.000Z",
    "category": "cycling",
    "attribute": "STR",
    "title": "Coastal loop",
    "attributes": { "distance_km": 32, "duration_min": 78, "elevation_m": 410 }
  },
  {
    "timestamp": "2026-06-05T20:00:00.000Z",
    "category": "reading",
    "attribute": "INT",
    "title": "Finished a novel",
    "attributes": { "pages": 60, "isbn": "978-0-000-00000-0" }
  },
  {
    "timestamp": "2026-06-07T00:00:00.000Z",
    "category": "museum",
    "attribute": "EXP",
    "title": "The Rijksmuseum"
  },
  {
    "timestamp": "2026-06-08T19:00:00.000Z",
    "category": "friends",
    "attribute": "CHA",
    "title": "Dinner with old university friends"
  }
]
```

`elevation_m` and `isbn` above are exactly the kind of "stored but not scored" extra detail described
above. The museum and dinner events carry no `attributes` at all, which is fine — they score 10 points
each.

## What this format is explicitly not

- **Not a full data export.** No photos, no attachments, no recipes, no routes, no itineraries. Rich
  media and domain detail stay in the app that owns them; only a summary crosses over.
- **Not deduplicated.** Importing the same file twice produces duplicate events. LifeStyleBuddy's
  `data-import` decided this was an acceptable limitation for its original use case ("moving to a new
  phone," a rare, one-shot action) and has not yet been re-evaluated for "several apps exporting
  routinely," which is a materially different usage pattern. Until it is, a source app's own export UI
  should make clear to the user that re-exporting and re-importing the same range will double-count
  it — that is the honest current state, not a hidden gap.
- **Not versioned.** There is no `formatVersion` field in the file today. If this format changes in a
  way that isn't backward compatible, there is currently no way for LifeStyleBuddy to tell an old file
  from a new one. See "Proposed extensions" below.
- **Not a live sync, not two-way.** LifeStyleBuddy only ever reads a file a human handed it. It never
  calls back into a source app, and a source app should never expect LifeStyleBuddy to acknowledge or
  report back on an import.
- **Not an identity system.** There is no user ID, account, or auth concept anywhere in this format.
  "Whose data this is" is established entirely by which device the file ends up on and who imports it
  — the same trust model `data-export`/`data-import` already use for a single user moving their own
  data between their own phones.

## Recommended checklist for a source app's own export feature

If you're building "export to LifeStyleBuddy" as a feature in a rich app's own SDD pipeline, these
are the acceptance criteria worth writing into that feature's own `1-spec.md`, adapted from how
LifeStyleBuddy's own `data-export` scoped itself:

1. Every field above that's marked required is always populated — never emit a row you know
   LifeStyleBuddy will reject.
2. `attribute` is chosen deliberately per activity, not defaulted to one value for everything your
   app logs.
3. `timestamp` is the UTC instant the activity happened, not the moment the export ran.
4. An empty history exports a clean, empty `[]` — not an error, not a missing file.
5. Whatever rich detail your app wants to keep for itself does not need to be squeezed into
   `attributes` "just in case" — only include metadata that's genuinely useful as a flat key-value
   fact about the activity.
6. The export is explicit and user-initiated — the same "nothing leaves without you asking" posture
   LifeStyleBuddy itself holds to, regardless of whether your own app is local-first or cloud-backed.

## Proposed extensions (NOT YET IMPLEMENTED)

These are ideas worth having, and explicitly *not* part of the format LifeStyleBuddy accepts today.
Do not build a source app that assumes any of these exist — an import carrying them will simply have
the extra fields ignored (or, for a `formatVersion` a future LifeStyleBuddy release chose to enforce,
possibly rejected). Each would need its own LifeStyleBuddy feature, through the same SDD pipeline as
everything else in that project, before a source app should rely on it.

- **`formatVersion`**, so a breaking future change to this document can be detected rather than
  silently mis-imported.
- **`source`**, a short string naming the exporting app (`"cooking-app"`, `"sport-activity-tracker"`),
  so LifeStyleBuddy could eventually show "imported from Cooking" on a timeline entry, and so a future
  dedup feature would have something to key on.
- **A dedup key** (e.g. a stable ID the source app generates, echoed back if LifeStyleBuddy ever needs
  to report what it already has) — the real fix for the "not deduplicated" limitation above, once the
  aggregator use case is common enough to justify the complexity.

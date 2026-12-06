# Activity Sync Protocol (v2) — APPROVED DESIGN, NOT IMPLEMENTED ANYWHERE

**Status:** Design approved by the user (hub, auth, retention, hosting); no code yet. Unlike `ACTIVITY-EXCHANGE-FORMAT.md` (v1), which documents what
LifeStyleBuddy's importer accepts today, nothing here exists yet — not in the hub, not in any source
app, not in LifeStyleBuddy. Build against v1 until this is approved and each side has a spec of its own.

v1 (manual file export/import) stays supported and is the fallback when sync is off or unreachable.

## Why

With several rich apps feeding LifeStyleBuddy, a manual export button per app will not get used.
Sync must be automatic, cheap on a free-tier database, and safe to repeat.

## Components

```
 Source app (cloud mode)  ──┐
 Source app (local mode)  ──┼─ push ─►  Sync Hub (small API + free Azure SQL)  ◄─ pull ── LifeStyleBuddy
 Source app (any)         ──┘
```

- **Source app** — SportActivityTracker, ExperiencesTracker, LearningSkillsTracker, MediaLogTracker,
  RecipesApp, … Pushes summaries of its own events. Local-mode apps push from the device; cloud-mode
  apps push from their backend. **Pull from each app was rejected:** a local-mode app has no server to
  pull from, and LifeStyleBuddy would need N endpoints and N credentials.
- **Sync Hub** — a small standalone service owning one table. No source app owns it. Not a copy of any
  app's backend.
- **LifeStyleBuddy** — read-only client of the hub. **Never connects to SQL directly:** the same
  rule every sibling app already has (no Azure credential in a mobile client).

## LifeStyleBuddy constraint change (decided)

The Zero Cloud constraint no longer applies; the user has lifted it. LifeStyleBuddy's CLAUDE.md is
amended to allow exactly one network client: the read-only hub sync. The quality gate's network-library
audit must be narrowed in the same feature that adds that client (allow the one HTTP/OAuth dependency,
keep Firebase/Supabase/Azure SDKs and direct SQL banned). Everything else stays offline-first: the app
must remain fully usable with sync off or unreachable.

## Event (v2)

All v1 fields and rules are unchanged (`timestamp`, `category`, `attribute`, `title`, `attributes`;
`points` ignored; same validation). Added:

| Field | Required | Rule |
|---|---|---|
| `source` | Yes | Stable lowercase app id: `sport`, `experiences`, `learning`, `media`, `recipes`. Never changes. |
| `sourceId` | Yes | The event's id inside the source app, as a string, stable for the event's lifetime. |

**Identity is `(source, sourceId)`.** Pushing it again overwrites the same row — this is what removes
v1's duplicate-import limitation. `updatedAt` is not sent; the hub assigns ordering (below), so source
clock skew can't break sync.

## Hub API (all JSON, HTTPS)

### `POST /v1/events:batch` — source → hub
Auth: OAuth 2.0 bearer token with the `events.write` scope (see "Authentication"). Body: `{ "events": [ ...v2 events... ] }`, max **200 events** per request.

Response `200`: `{ "results": [ { "sourceId": "…", "status": "created|updated|unchanged|rejected", "reason": "…" } ] }`.

- **Per-row results, not all-or-nothing.** One bad row must not block hundreds of good ones. This
  differs from v1 files deliberately. LifeStyleBuddy still re-validates on pull with v1's rules.
- **`unchanged`** (identical content) must not bump ordering — otherwise a re-push loop makes every
  reader re-download everything.
- Idempotent: safe to retry the whole batch.

### `GET /v1/events?after={seq}&limit={n}` — LifeStyleBuddy ← hub
Returns `{ "events": [ ...v2 events... ], "nextCursor": n, "hasMore": bool }`: events with `seq > after`, ascending, max 500. `seq` is a
hub-assigned monotonically increasing number **bumped on every create or update**, so an edited event
reaches readers again. Cursor by `seq`, never by timestamp.

Auth: OAuth 2.0 bearer token with the `events.read` scope.

### `GET /v1/status`
Cheap health/wake probe (no table scan). Lets a client distinguish "database waking up" from "broken."

## Authentication (decided: OAuth across apps)

All apps already plan OAuth sign-in, so the hub uses it too rather than inventing API keys.

- **Hub** is an OAuth 2.0 resource server: it validates JWT access tokens (issuer, audience = the hub,
  expiry, scope). It issues no tokens and stores no passwords.
- **One identity provider for the hub.** Recommended: Microsoft Entra (External ID), federating Google /
  Facebook sign-in if wanted. Apps may let users log in however they like; the hub only needs one
  consistent subject. The hub keys a user on `(issuer, sub)`, never on email.
- **LifeStyleBuddy** signs the user in with authorization-code + **PKCE** (public client, no secret in
  the app), scope `events.read`; tokens live in secure storage.
- **Local-mode source apps** (data on the device) do the same, scope `events.write` — the user's
  delegated token, no secret shipped in the app.
- **Cloud-mode source apps** push from their backend. Either forward the user's token, or use the
  client-credentials flow with an app role `Events.Write` (secret in App Service settings / Key Vault,
  never in the repo). While there is a single user, the hub maps a service principal to the owner.
- Open point: the scope/role names above are proposals; confirm when the identity provider is chosen.

## Hosting (decided: Azure free tier, North Europe)

The hub follows the same free-tier recipe as the apps (see their CLAUDE.md "Azure Hosting" section):
Linux App Service F1 (reuse the subscription's existing F1 plan if present — only one Linux F1 plan is
allowed per subscription), GitHub Actions zip deploy, and Azure SQL **serverless free offer**
(`useFreeLimit: true`, `AutoPause`, `GP_S_Gen5`, capacity 1, `minCapacity 0.5`, `autoPauseDelay 60`) in
North Europe, in its own resource group. **Budget note:** the subscription allows 10 free SQL databases
in total, so the hub is one more against that cap, alongside each app's own database. The Linux-F1 and
free-SQL caps are subscription-wide, not per resource group.

## Sync schedule — automatic, opportunistic, cheap

Mobile OSes do not reliably run background work, so **do not depend on it.** The design is lazy:

1. On app open / return to foreground, if `now − lastSuccessfulSync ≥ interval`, sync. Otherwise do
   nothing — **no request at all.**
2. Pushers send only events changed since their local watermark. Nothing changed → no request.
3. Defaults (configurable per app, per user): **interval 6 h, minimum 1 h**; a hard cooldown so a
   crash-restart loop can't re-sync. Background execution, where the platform offers it, is a bonus
   that runs the same check — never the mechanism.
4. **Failure:** exponential backoff (15 min → 1 h → interval), never user-facing noise. A failed sync
   is silent; a stale one just shows "last synced …".
5. **Cold database:** serverless free tiers pause when idle and take a while to resume. Use a long
   timeout (≈60 s) and treat timeout/503 as "try later," not an error.
6. The hub enforces its own limit (e.g. 60 requests/hour/source) as a backstop against a buggy client
   spending the free-tier budget.

Verify the current free-tier compute and storage limits when sizing intervals — they change.

## LifeStyleBuddy side (what changes there)

- A local `(source, sourceId) → event id` mapping, and a stored `lastSeq` cursor.
- Import becomes **upsert**: unknown pair → insert; known pair → update title/category/attributes and
  recompute points. Today's importer always inserts new rows.
- `local_day` is computed at pull time under the device's timezone then — the same stated limitation
  as v1 import. An event's frozen day is not preserved across sync.
- Pulled events pass the existing v1 validation; a row failing it is skipped and logged, not fatal.

## Privacy

- Summaries only: when, what kind, how much. No notes, photos, routes, recipes.
- Each source app has an **allowlist of exportable types** and a per-source user opt-in. Sensitive
  types are excluded by default — notably HabitsReflectionTracker's `MoodEntry` and `JournalEntry`,
  which must not enter the hub at all.
- Hub rows are the user's data: the hub must support deleting everything for a user/source.

## Non-goals (v2)

- **Deletes/tombstones.** Deleting in a source app does not remove it from LifeStyleBuddy. Revisit if
  it bites; needs a `deleted` flag and reader handling.
- Real-time, push notifications, or two-way sync (LifeStyleBuddy never writes back).
- Multi-user. Single user for now; keep a `userId` column so adding it is additive.
- Conflict resolution: last write wins per `(source, sourceId)`.

## Retention (decided: option A)

An event row is roughly 300 bytes, so even 100 000 events is tens of MB. On the free tier the scarce
resource is **compute and wake-ups, not storage** — so retention should be chosen for correctness, not
for saving space. Options:

| Option | What it means | Trade-off |
|---|---|---|
| **A. Latest-per-event, kept forever** (recommended) | One row per `(source, sourceId)`, updated in place. No expiry. | Smallest and simplest; matches last-write-wins. Edit history is lost (nobody needs it). The hub doubles as a re-fetchable backup if LifeStyleBuddy is reinstalled or a second device appears. |
| B. Transit buffer | Delete rows once every reader's cursor has passed them, or after N days. | Keeps the table tiny, but a reinstalled LifeStyleBuddy cannot rebuild its history from the hub, and the hub stops being any kind of backup. |
| C. Full audit history | Keep every version of every event. | Grows without bound for no user-visible benefit; extra writes spend the free compute budget. |

Whatever is chosen, the hub must offer **delete-all for a user or a source** (privacy, and starting
over). That is deletion of the user's own data on request, not per-event tombstone sync (still out of
scope).

## Decisions (all settled)

1. **Hub name: ActivityHub.** Repo `ActivityHub`, resource group `rg-activityhub`, web app
   `activityhub-api`, database `activityhub-db`, North Europe, same subscription as the apps.
2. **Identity provider:** Microsoft Entra External ID (federating Google/Facebook as wanted); scope
   names `events.read` / `events.write`, app role `Events.Write`.
3. **Retention:** option A, latest version per event, kept forever, plus delete-all per user/source.
4. **RecipesApp:** included; pushes from its Azure backend. Needs its own spec.
5. **Zero Cloud:** lifted for LifeStyleBuddy (see above).

Next steps: ActivityHub's own scaffold and Gate 1 spec; a LifeStyleBuddy `hub-sync` feature (upsert
import, cursor, OAuth+PKCE client); a push-sync feature in each source app.

## Migration from v1

v1 files remain valid. A v1 file importer may accept optional `source`/`sourceId` when present and
upsert on them, so file import and sync can coexist without duplicating each other.

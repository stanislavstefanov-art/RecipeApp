# ADR 0003 — Flutter Android frontend (third, independent frontend)

- Status: Accepted (2026-12-06)
- Spec: `Docs/specs/FL-1-flutter-foundation.md` · Plan: `Docs/Plans/FL-1-flutter-foundation.md`

## Context

RecipesApp already has two independent web frontends (React, Angular; see ADR 0001) over one .NET API. Two needs
the web apps cannot meet:

- **Voice input.** `Docs/VOICE-REQUIREMENTS.md` (V0.1) forbids cloud speech; browser `SpeechRecognition` sends audio to
  a cloud service, so dictation, voice quick-add and hands-free commands are non-conformant on the web. The platform
  recognizer is only reachable from a native app. Hands-free use while cooking is the strongest case.
- **Offline use** in the kitchen and in shops, and fewer wake-ups of the free-tier Azure SQL database.

Every sibling app (ToDoApp, DietAssistant, SportActivityTracker, …) is already Flutter + Riverpod, so patterns and
tooling are shared.

## Decision

Add `/FrontendFlutter`: an Android-only Flutter app, independent of the React and Angular apps (no shared source).

- **Offline-first.** Screens read only from a per-user drift (SQLite) database. A pure-Dart sync engine pulls
  changes. Later phases queue offline edits as commands in an outbox and replay them through the existing endpoints
  (not a dedicated record-sync API, which would bypass command handlers and validators).
- **Additive backend support.** `Recipe.UpdatedAt` + an app-managed `Version` (an integer, not `rowversion`, so it
  also works on the in-memory provider used by local mock mode) and `GET /api/recipes/sync?changedSince=&ids=`
  returning `{serverTime, items, liveIds}`. Deletions are detected from `liveIds` instead of tombstones. Existing
  endpoints and the web apps are unchanged apart from two appended `RecipeDto` fields.
- **"Ride an existing wake" schedule.** Azure SQL serverless is billed per wake window, so automatic syncs run only
  on app open/resume when the pull interval (default 6 h, 1–24 h) has passed; pull-to-refresh and "Sync now" always
  run; nothing runs on a background timer. Back-off 15 min → 1 h → interval; `503 Retry-After` is treated as the
  database waking.
- **Phased delivery** FL-1 … FL-10 (see the spec's roadmap). FL-1: foundation, sign-in, sync pull, recipes read-only.

## Consequences

- Every user-visible feature now exists three times; Flutter ships only a subset until FL-10.
- Each synced aggregate needs an additive migration (`UpdatedAt`/`Version`) and a `changedSince` query; the owner
  applies migrations to Azure SQL.
- Offline writes (FL-2+) bring conflict handling (`If-Match` → 409) and idempotency keys (kept 30 days).
- Deletes always need connectivity; AI features are online-only.
- Android release builds are HTTPS-only; debug builds allow cleartext for the local API.

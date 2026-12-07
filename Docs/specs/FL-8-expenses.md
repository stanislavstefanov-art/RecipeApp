# FL-8 — Expenses (Flutter app + additive backend)

Record and review the household's spending on the phone, offline, and finish the one shopping action FL-3 had to leave
online: "bought, with an expense". Builds on the FL-3/FL-5 sync design.

## Decisions taken without a gate (owner: "no stops for approvals")

- **Same shape as the cooking log.** An expense is only ever recorded or deleted, never edited, so the time it was
  recorded is the change signal and deletions come from `liveIds`. Own queue (`logExpense`, `deleteExpense`), no conflict
  screen. A 404 on a delete means "already gone"; any other refusal is parked with the reason on the expenses screen
  (warning icon + Dismiss) and blocks only that expense.
- **Money is whole cents on the phone** (`amountCents`), converted at the edges (the API speaks decimals). Typed amounts
  accept `12,5` or `12.50` (at most two decimals, positive); `19.99` from the server rounds to exactly 1999 cents.
- **The monthly report is computed on the phone** from the expenses it has (so it works offline): totals per currency
  (different currencies are never added together) with a per-category breakdown, a month at a time. The server's
  `monthly-report` endpoint is not used.
- **Recorded in the app:** amount, currency (EUR default; EUR / BGN / USD / GBP), day (never in the future), category (the
  seven server categories), optional note, and the household when the user has more than one. Receipt items are not
  edited on the phone; receipt scanning and spending insights are AI features (FL-9).
- **"Bought, with an expense" offline.** A payments button on each item still to buy asks the price (category fixed to
  food, description defaults to the product), then in one step ticks the item locally, records the expense locally and
  queues **one** shopping request, which the server turns into the purchase and the expense with the **same id**. A replay
  records the expense once.
- Settings → "Your data" → Expenses (`/expenses`).

## Backend (additive)

| Change | Detail |
|---|---|
| `Expense.CreatedAt` | When it was recorded. Migration `AddExpenseCreatedAt` (default `SYSDATETIMEOFFSET()`, index); existing rows get the migration time, which only means they are re-sent once to a phone that has not seen them. |
| `GET /api/expenses/sync?changedSince=&ids=` | `{serverTime, items:[{id,householdId,amount,currency,expenseDate,category,description,sourceType,sourceReferenceId,createdAt}], liveIds}`, scoped to the caller's households. Same validation as the other syncs. Separate `IExpenseSyncReader`. |
| Client ids | `POST /api/expenses` and `…/purchase-with-expense` accept an optional id; a replay returns the same expense / records it once; an id owned by another household is a 409. |
| **Security fix** | `DELETE /api/expenses/{id}` never checked the household: any signed-in user could delete any expense by id. It now requires membership and otherwise answers 404 (as if it did not exist). |

Deploy: apply `AddExpenseCreatedAt` to Azure SQL after merge (the CI deploy applies it at startup; verify with the
dry-run script).

## Flutter

- Drift schema v7: `ExpenseEntries`, `ExpenseOutboxCommands` (upgrade covered by the migration test).
- `lib/features/expenses/` (tables, DTO, queue + sender + pusher, repository + sync resource, report logic, add dialog,
  screen). A new shopping command `purchaseWithExpense`.
- A fifth `SyncResource` (`expenses`) and a fifth pusher; the "oldest pending edit" rule covers every queue. The change
  stream has its own SQL text (drift shares streams by SQL, see FL-5).
- Strings (including the seven category names) in English and Bulgarian.

## Verification

- Backend: 223 non-Docker tests pass (client-id replay and conflict, the delete authorization, sync handler and validator,
  purchase replay). `ExpensesSyncEndpointTests` runs in CI after merge.
- Real API (mock mode): the seeded 10 expenses sync with `createdAt`; a create and its replay are 201/201 with one expense;
  an incremental sync returns only the new one; another household's id is 403; purchase-with-expense and its replay are
  204/204 with exactly one expense for the client id; delete 204 then 404; the deleted expense leaves `liveIds`.
- Flutter: `flutter analyze` clean; 388 tests pass (28 new: report logic, repository and queue, HTTP bodies, sync resource,
  the screens and the shopping action).
- **Not yet done:** on-device check.

## Manual device checklist
1. Settings → Expenses: this month's totals (per currency and category) match the web app. Previous/next month work.
2. Add an expense in airplane mode (amount `12,5`, a note, a category): it shows at once as "Waiting to sync"; reopen the
   app, reconnect, Sync now: the web app has it once.
3. Delete one in airplane mode: gone at once; after sync gone in the web app too.
4. Shopping list → payments button on an item → price → the item is ticked and an expense appears; after sync the web app
   shows the item bought and exactly one expense.

## Non-goals
Editing an expense, receipt scanning (FL-9), spending insights (FL-9), budgets, recurring expenses, exporting.

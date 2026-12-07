# FL-9: AI features on the phone

The web apps use the backend's Claude-backed features (claude-haiku-4-5, key in Key Vault). The phone reaches the same
endpoints. No backend change.

## Rules for every AI feature on the phone

- **Online only, on a tap.** Never automatic, never on opening a screen, never in a background sync. Each call spends
  the owner's Anthropic tokens.
- **Offline or server asleep:** one plain line (the usual `errorMessage`), nothing opens, nothing is queued.
- **Suggestions are never saved by the AI step.** The result pre-fills the normal form or list for review; the existing
  offline-first save path does the saving.
- **Tests use fakes** (`FakeAiApi`); local wire checks use the stub providers. No real tokens are spent in testing.

## Slices (one PR each)

| Slice | Feature | Endpoint |
|---|---|---|
| FL-9a | Receipt scan, spending insights (Expenses screen) | `POST /api/expenses/extract-receipt`, `GET /api/expenses/insights` |
| FL-9b | Ingredient substitutions, recipe import from text / URL | `POST /api/recipes/suggest-substitutions`, `/import`, `/import/url` |
| FL-9c | Recipe critique, nutrition, scale | `POST /api/recipes/{id}/critique`, `/analyse-nutrition`, `/scale` |
| FL-9d | Meal-plan suggestions (single, multi-agent, workflow) and accept | `/api/meal-plans/suggest*`, `/workflow/*`, `/accept-suggestion` |

## FL-9a

- Expenses app bar gets two buttons: **scan a receipt** and **spending insights**.
- Scan: choose camera or gallery, the photo (already scaled to 1600 px) is uploaded; the answer pre-fills the add-expense
  dialog (amount, currency if known, date clamped to today, merchant as the note). The user reviews and presses Save.
  An unknown currency falls back to the default; a future date falls back to today.
- Insights: for the month on screen, a dialog with the summary, key findings and suggestions, plus a line when the
  assistant flags the result for review.

## FL-9b

- Recipe page: each ingredient gets a swap button. One call when it is tapped (recipe name sent as context). The dialog
  lists substitutes with the reason and any quantity advice; "Use this" renames the ingredient through the normal offline
  edit (quantity and unit kept). Closing changes nothing.
- Recipe list: an "Import a recipe" button opens a screen with a text box and an address box. The address wins when both
  are filled. The result is shown as a draft (title, ingredients, steps, a warning when the assistant flags it for
  review). Only **Create this recipe** makes it: a normal offline recipe (default household, type 1, origin 1), with each
  ingredient (missing amount becomes 1, missing unit empty) and step added through the offline editor.
- Local check: text import and substitutions have stub providers; **URL import has none in the backend** (it always calls
  Claude and fails with "Claude API key is missing" locally), so it can only be tried against a real key.

# FL-16 Recipe list filters

**Parity:** the recipe list on the web filters by type, source (made by hand or imported), kind (home, borrowed, bought), minimum star rating and ingredient. The phone only had a text search (name or ingredient), which already covers the ingredient filter.

## Backend (additive)
`RecipeDto` (what `GET /api/recipes/sync` returns) gets a trailing `IsImported` (default false), filled by `RecipeDtoMapper`. One unit test. Older callers are unaffected.

## Phone
- `recipes.is_imported` (bool, default false); schema v10, added by `from < 10` (recipes exist since v1). The migration forgets the recipes sync watermark (`_forceFullPull('recipes')`), so the next sync pulls every recipe in full and existing ones get the flag. The same is done for the meal-plan watermark in the v8 step (assignments, FL-6.3) and the cooking-log watermark in the v9 step (who cooked, FL-14): a normal pull only brings rows changed since the last one, and those columns are filled by the server.
- `RecipeFilter` (type, source, kind, minimum stars) in `recipe_search.dart`; `filterRecipes(items, query, filter:)` applies the filter and the text search together, with the web's rules: a minimum rating leaves out unrated recipes.
- A filter button next to the search box opens a bottom sheet with four dropdowns and "Show" / "Clear filters". A badge on the button shows how many are set. When nothing matches, the empty state offers "Clear filters".
- The filter is not remembered between visits (the web does not either).

## Tests
`recipe_filter_test.dart` (each filter, combined, with the search text, the flag in the database), two list-screen tests (sheet narrows, counts and clears; no match then clear), the v9 migration test. Two older migration fixtures got a recipes table, which any real database has.

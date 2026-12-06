# Recipe Seasonality Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add a `Seasonality` field to each recipe (default: AllYear; options: Spring, Summer, Autumn, Winter) and pass it to the AI meal plan suggestion so the generator prefers seasonally appropriate recipes.

**Architecture:** A new `Season` enum (AllYear=0, Spring=1, Summer=2, Autumn=3, Winter=4) stored as an int column on the `Recipes` table; a `SetSeasonality` CQRS slice controls it; the suggestion handler derives the current season from the plan's `StartDate` and passes seasonality per recipe to the AI service via an extended `AvailableRecipeDto`; the prompt is extended with seasonality guidance; both React and Angular frontends expose a dropdown in recipe details.

**Tech Stack:** .NET 10 / Clean Architecture / MediatR / EF Core / FluentValidation / ErrorOr; React 19 + TanStack Query + Zod + i18next; Angular standalone + signals + rxResource + ngx-translate

---

## File Map

| File | Change |
|---|---|
| `Backend/src/Recipes.Domain/Enums/Season.cs` | Create — new `Season` enum |
| `Backend/src/Recipes.Domain/Entities/Recipe.cs` | Modify — add `Seasonality` property + `SetSeasonality()` |
| `Backend/src/Recipes.Infrastructure/Persistence/Configurations/RecipeConfiguration.cs` | Modify — map `Seasonality` column |
| `Backend/src/Recipes.Infrastructure/Migrations/` | Create — `AddRecipeSeasonality` migration |
| `Backend/src/Recipes.Application/Recipes/SetSeasonality/SetSeasonalityCommand.cs` | Create |
| `Backend/src/Recipes.Application/Recipes/SetSeasonality/SetSeasonalityValidator.cs` | Create |
| `Backend/src/Recipes.Application/Recipes/SetSeasonality/SetSeasonalityHandler.cs` | Create |
| `Backend/src/Recipes.Application/Recipes/GetRecipe/GetRecipeQuery.cs` | Modify — add `Seasonality` to `RecipeDto` |
| `Backend/src/Recipes.Application/Recipes/GetRecipe/GetRecipeHandler.cs` | Modify — map `Seasonality` |
| `Backend/src/Recipes.Application/MealPlans/SuggestMealPlan/MealPlanSuggestionRequestDto.cs` | Modify — add `Seasonality` to `AvailableRecipeDto` and `CurrentSeason` to request |
| `Backend/src/Recipes.Application/MealPlans/SuggestMealPlan/SuggestMealPlanHandler.cs` | Modify — derive current season, pass to request |
| `Backend/Docs/Prompts/meal-plan-suggestion-prompt.md` | Modify — add seasonality section |
| `Backend/src/Recipes.Api/Endpoints/RecipesEndpoints.cs` | Modify — add `PUT /api/recipes/{id}/seasonality` |
| `Frontend/src/features/recipes/schemas.ts` | Modify — add `seasonality` field |
| `Frontend/src/api/recipes.ts` | Modify — add `setSeasonality()` |
| `Frontend/src/features/recipes/hooks/useSetSeasonality.ts` | Create |
| `Frontend/src/pages/recipes/RecipeDetailsPage.tsx` | Modify — add seasonality dropdown |
| `Frontend/src/locales/bg.json` | Modify — add `enums.season.*` + `recipes.seasonality` |
| `Frontend/src/locales/en.json` | Modify — same keys |
| `FrontendAngular/src/app/api/recipes.dto.ts` | Modify — add `seasonality` + `SetSeasonalityRequest` |
| `FrontendAngular/src/app/api/recipes.client.ts` | Modify — add `setSeasonality()` |
| `FrontendAngular/src/app/features/recipes/recipes-details.ts` | Modify — add signal + handler |
| `FrontendAngular/src/app/features/recipes/recipes-details.html` | Modify — add dropdown |
| `FrontendAngular/public/i18n/bg.json` | Modify — same keys as React |
| `FrontendAngular/public/i18n/en.json` | Modify — same keys as React |

---

## Task 1: Domain — Season enum and Recipe.Seasonality

**Files:**
- Create: `Backend/src/Recipes.Domain/Enums/Season.cs`
- Modify: `Backend/src/Recipes.Domain/Entities/Recipe.cs`

- [ ] **Step 1: Create Season enum**

```csharp
// Backend/src/Recipes.Domain/Enums/Season.cs
namespace Recipes.Domain.Enums;

public enum Season
{
    AllYear = 0,
    Spring = 1,
    Summer = 2,
    Autumn = 3,
    Winter = 4,
}
```

- [ ] **Step 2: Add Seasonality to Recipe entity**

In `Recipe.cs`, add the property and method (after the `IsImported` property):

```csharp
public Season Seasonality { get; private set; } = Season.AllYear;
```

And add the method (after `SetDifficulty`):

```csharp
public void SetSeasonality(Season season) => Seasonality = season;
```

- [ ] **Step 3: Build to confirm**

```bash
dotnet build Backend/Recipes.sln -v quiet
```

Expected: `Build succeeded.`

- [ ] **Step 4: Commit**

```bash
git add Backend/src/Recipes.Domain/Enums/Season.cs Backend/src/Recipes.Domain/Entities/Recipe.cs
git commit -m "feat(domain): add Season enum and Recipe.Seasonality property"
```

---

## Task 2: EF Core — Map column and migrate

**Files:**
- Modify: `Backend/src/Recipes.Infrastructure/Persistence/Configurations/RecipeConfiguration.cs`
- Create: migration files (auto-generated)

- [ ] **Step 1: Add EF mapping**

In `RecipeConfiguration.cs`, add after the `IsImported` property mapping (before the `ImageUrl` mapping):

```csharp
builder.Property(r => r.Seasonality)
    .HasConversion<int>()
    .IsRequired()
    .HasDefaultValue(Season.AllYear);
```

Add the `using` at the top of the file:
```csharp
using Recipes.Domain.Enums;
```

- [ ] **Step 2: Generate migration**

```bash
dotnet ef migrations add AddRecipeSeasonality \
  --project Backend/src/Recipes.Infrastructure \
  --startup-project Backend/src/Recipes.Api
```

Expected: `Done. To undo this action, use 'ef migrations remove'`

- [ ] **Step 3: Review generated migration Up() method**

The migration should contain:
```csharp
migrationBuilder.AddColumn<int>(
    name: "Seasonality",
    table: "Recipes",
    type: "int",
    nullable: false,
    defaultValue: 0);
```

Verify this is present before continuing.

- [ ] **Step 4: Build to confirm**

```bash
dotnet build Backend/Recipes.sln -v quiet
```

Expected: `Build succeeded.`

- [ ] **Step 5: Commit**

```bash
git add Backend/src/Recipes.Infrastructure/Persistence/Configurations/RecipeConfiguration.cs \
        Backend/src/Recipes.Infrastructure/Migrations/ \
        Backend/src/Recipes.Infrastructure/Migrations/RecipesDbContextModelSnapshot.cs
git commit -m "feat(infra): add Seasonality column to Recipes table"
```

---

## Task 3: Application — SetSeasonality slice

**Files:**
- Create: `Backend/src/Recipes.Application/Recipes/SetSeasonality/SetSeasonalityCommand.cs`
- Create: `Backend/src/Recipes.Application/Recipes/SetSeasonality/SetSeasonalityValidator.cs`
- Create: `Backend/src/Recipes.Application/Recipes/SetSeasonality/SetSeasonalityHandler.cs`

- [ ] **Step 1: Create the command**

```csharp
// Backend/src/Recipes.Application/Recipes/SetSeasonality/SetSeasonalityCommand.cs
using ErrorOr;
using MediatR;

namespace Recipes.Application.Recipes.SetSeasonality;

public sealed record SetSeasonalityCommand(Guid RecipeId, int Seasonality)
    : IRequest<ErrorOr<Success>>;
```

- [ ] **Step 2: Create the validator**

```csharp
// Backend/src/Recipes.Application/Recipes/SetSeasonality/SetSeasonalityValidator.cs
using FluentValidation;
using Recipes.Domain.Enums;

namespace Recipes.Application.Recipes.SetSeasonality;

public sealed class SetSeasonalityValidator : AbstractValidator<SetSeasonalityCommand>
{
    public SetSeasonalityValidator()
    {
        RuleFor(x => x.RecipeId).NotEmpty();
        RuleFor(x => x.Seasonality)
            .Must(v => Enum.IsDefined(typeof(Season), v))
            .WithMessage("Invalid seasonality value.");
    }
}
```

- [ ] **Step 3: Create the handler**

```csharp
// Backend/src/Recipes.Application/Recipes/SetSeasonality/SetSeasonalityHandler.cs
using ErrorOr;
using MediatR;
using Recipes.Domain.Enums;
using Recipes.Domain.Primitives;
using Recipes.Domain.Repositories;

namespace Recipes.Application.Recipes.SetSeasonality;

public sealed class SetSeasonalityHandler : IRequestHandler<SetSeasonalityCommand, ErrorOr<Success>>
{
    private readonly IRecipeRepository _repository;

    public SetSeasonalityHandler(IRecipeRepository repository)
    {
        _repository = repository;
    }

    public async Task<ErrorOr<Success>> Handle(SetSeasonalityCommand request, CancellationToken cancellationToken)
    {
        var recipe = await _repository.GetByIdAsync(RecipeId.From(request.RecipeId), cancellationToken);
        if (recipe is null)
            return Error.NotFound("Recipe.NotFound", $"Recipe '{request.RecipeId}' was not found.");

        recipe.SetSeasonality((Season)request.Seasonality);
        await _repository.SaveChangesAsync(cancellationToken);
        return Result.Success;
    }
}
```

- [ ] **Step 4: Build**

```bash
dotnet build Backend/Recipes.sln -v quiet
```

Expected: `Build succeeded.`

- [ ] **Step 5: Commit**

```bash
git add Backend/src/Recipes.Application/Recipes/SetSeasonality/
git commit -m "feat(app): add SetSeasonality CQRS slice"
```

---

## Task 4: API — endpoint + DTO

**Files:**
- Modify: `Backend/src/Recipes.Api/Endpoints/RecipesEndpoints.cs`
- Modify: `Backend/src/Recipes.Application/Recipes/GetRecipe/GetRecipeQuery.cs`
- Modify: `Backend/src/Recipes.Application/Recipes/GetRecipe/GetRecipeHandler.cs`

- [ ] **Step 1: Add `Seasonality` to `RecipeDto`**

In `GetRecipeQuery.cs`, extend the `RecipeDto` record by adding `int Seasonality` as the last parameter:

```csharp
public sealed record RecipeDto(
    Guid Id,
    string Name,
    IReadOnlyList<IngredientDto> Ingredients,
    IReadOnlyList<RecipeStepDto> Steps,
    double? AverageStars,
    int RatingCount,
    IReadOnlyList<RecipeRatingDto> Ratings,
    RecipeRatingDto? MyRating,
    string? ImageUrl,
    int? DifficultyLevel,
    int RecipeType,
    int Origin,
    int MealsPerCook,
    IReadOnlyList<int> AppropriateForMealTypes,
    int Seasonality);
```

- [ ] **Step 2: Map Seasonality in the handler**

In `GetRecipeHandler.cs`, find the `RecipeDto(...)` constructor call and add `(int)recipe.Seasonality` as the last argument. The file is at `Backend/src/Recipes.Application/Recipes/GetRecipe/GetRecipeHandler.cs`. Read it first to find the exact call site, then add the field.

The new last line of the RecipeDto instantiation should be:
```csharp
(int)recipe.Seasonality);
```

- [ ] **Step 3: Add the API endpoint and request record**

In `RecipesEndpoints.cs`, add the using:
```csharp
using Recipes.Application.Recipes.SetSeasonality;
```

Add the endpoint after the existing `PUT /{id}/appropriate-for` route (around line 144):
```csharp
group.MapPut("/{id:guid}/seasonality", async (Guid id, SetSeasonalityRequest request, ISender sender, CancellationToken ct) =>
{
    var result = await sender.Send(new SetSeasonalityCommand(id, request.Seasonality), ct);
    return result.ToHttpResult(_ => Results.NoContent());
});
```

Add the request record at the bottom of the file (with the other records):
```csharp
public sealed record SetSeasonalityRequest(int Seasonality);
```

- [ ] **Step 4: Build**

```bash
dotnet build Backend/Recipes.sln -v quiet
```

Expected: `Build succeeded.`

- [ ] **Step 5: Commit**

```bash
git add Backend/src/Recipes.Api/Endpoints/RecipesEndpoints.cs \
        Backend/src/Recipes.Application/Recipes/GetRecipe/GetRecipeQuery.cs \
        Backend/src/Recipes.Application/Recipes/GetRecipe/GetRecipeHandler.cs
git commit -m "feat(api): expose Seasonality on RecipeDto and add PUT /api/recipes/{id}/seasonality"
```

---

## Task 5: Meal plan suggestion — pass seasonality to AI

**Files:**
- Modify: `Backend/src/Recipes.Application/MealPlans/SuggestMealPlan/MealPlanSuggestionRequestDto.cs`
- Modify: `Backend/src/Recipes.Application/MealPlans/SuggestMealPlan/SuggestMealPlanHandler.cs`
- Modify: `Backend/Docs/Prompts/meal-plan-suggestion-prompt.md`

- [ ] **Step 1: Extend `AvailableRecipeDto` and `MealPlanSuggestionRequestDto`**

In `MealPlanSuggestionRequestDto.cs`, add `int Seasonality = 0` as the last parameter of `AvailableRecipeDto`:

```csharp
public sealed record AvailableRecipeDto(
    Guid RecipeId,
    string Name,
    int RecipeType,
    int MealsPerCook,
    IReadOnlyList<int> AppropriateForMealTypes,
    IReadOnlyList<AvailableRecipeVariationDto> Variations,
    int Seasonality = 0);
```

Also add `string? CurrentSeason = null` to `MealPlanSuggestionRequestDto` (as the last optional parameter):

```csharp
public sealed record MealPlanSuggestionRequestDto(
    string Name,
    DateOnly StartDate,
    int NumberOfDays,
    IReadOnlyList<int> MealTypes,
    HouseholdPlanningProfileDto Household,
    IReadOnlyList<AvailableRecipeDto> AvailableRecipes,
    IReadOnlyDictionary<int, IReadOnlyList<Guid>>? PersonsPerMealType = null,
    IReadOnlyList<string>? AvailableIngredients = null,
    IReadOnlyList<RecentlyCookedDto>? RecentlyCookedRecipes = null,
    string? CurrentSeason = null);
```

- [ ] **Step 2: Derive current season in the handler**

In `SuggestMealPlanHandler.cs`, add a private static helper method at the bottom of the class (before the closing `}`):

```csharp
private static string GetSeasonName(DateOnly date) => date.Month switch
{
    3 or 4 or 5 => "Spring",
    6 or 7 or 8 => "Summer",
    9 or 10 or 11 => "Autumn",
    _ => "Winter",
};
```

Then in the `Handle` method, update the `suggestionRequest` construction. Find the `new MealPlanSuggestionRequestDto(...)` call and:

1. In the `AvailableRecipeDto` projection, add `(int)x.Seasonality` as the last argument:
```csharp
recipes.Select(x => new AvailableRecipeDto(
    x.Id.Value,
    x.Name.Value,
    (int)x.RecipeType,
    x.MealsPerCook,
    x.AppropriateForMealTypes.Select(m => (int)m).ToList(),
    x.Variations.Select(v => new AvailableRecipeVariationDto(
        v.Id.Value,
        v.Name,
        v.Notes,
        v.IngredientAdjustmentNotes)).ToList(),
    (int)x.Seasonality))
.ToList(),
```

2. Add `CurrentSeason: GetSeasonName(request.StartDate)` as the last argument to `MealPlanSuggestionRequestDto`:
```csharp
var suggestionRequest = new MealPlanSuggestionRequestDto(
    request.Name,
    request.StartDate,
    request.NumberOfDays,
    request.MealTypes,
    new HouseholdPlanningProfileDto(...),
    recipes.Select(...).ToList(),
    request.PersonsPerMealType,
    availableIngredients,
    recentlyCookedRecipes.Count > 0 ? recentlyCookedRecipes : null,
    CurrentSeason: GetSeasonName(request.StartDate));
```

- [ ] **Step 3: Update the AI prompt**

Append this block to `Backend/Docs/Prompts/meal-plan-suggestion-prompt.md`:

```markdown

Seasonality guidance:
- The request includes a currentSeason field (e.g., "Summer") derived from the plan start date.
- Each available recipe has a seasonality field: 0=AllYear, 1=Spring, 2=Summer, 3=Autumn, 4=Winter.
- AllYear (0) recipes match every season and should be used freely.
- When a recipe's seasonality matches the currentSeason, prefer it over AllYear alternatives where appropriate.
- Strongly de-prioritize recipes whose seasonality does not match the currentSeason (e.g., a Summer recipe in Winter).
- Only use out-of-season recipes when no suitable in-season or AllYear alternatives exist for the required meal type and dietary constraints.
```

- [ ] **Step 4: Build**

```bash
dotnet build Backend/Recipes.sln -v quiet
```

Expected: `Build succeeded.`

- [ ] **Step 5: Commit**

```bash
git add Backend/src/Recipes.Application/MealPlans/SuggestMealPlan/MealPlanSuggestionRequestDto.cs \
        Backend/src/Recipes.Application/MealPlans/SuggestMealPlan/SuggestMealPlanHandler.cs \
        Backend/Docs/Prompts/meal-plan-suggestion-prompt.md
git commit -m "feat(app): pass recipe seasonality and current season to meal plan AI suggestion"
```

---

## Task 6: React frontend — schema, API, hook, UI, i18n

**Files:**
- Modify: `Frontend/src/features/recipes/schemas.ts`
- Modify: `Frontend/src/api/recipes.ts`
- Create: `Frontend/src/features/recipes/hooks/useSetSeasonality.ts`
- Modify: `Frontend/src/pages/recipes/RecipeDetailsPage.tsx`
- Modify: `Frontend/src/locales/bg.json`
- Modify: `Frontend/src/locales/en.json`

- [ ] **Step 1: Add i18n keys**

In `Frontend/src/locales/bg.json`, find the `"enums"` section and add a `"season"` block:
```json
"season": {
  "0": "Всесезонна",
  "1": "Пролет",
  "2": "Лято",
  "3": "Есен",
  "4": "Зима"
}
```

Also add under `"recipes"` (find `"recipes"` key at the top level):
```json
"seasonality": "Сезонност"
```

In `Frontend/src/locales/en.json`, add:
```json
"season": {
  "0": "All Year",
  "1": "Spring",
  "2": "Summer",
  "3": "Autumn",
  "4": "Winter"
}
```

And under `"recipes"`:
```json
"seasonality": "Seasonality"
```

- [ ] **Step 2: Extend the Zod schema**

In `Frontend/src/features/recipes/schemas.ts`, in `recipeDetailsSchema`, add `seasonality` after `myRating`:

```typescript
export const recipeDetailsSchema = z.object({
  id: z.string().uuid(),
  name: z.string(),
  ingredients: z.array(recipeIngredientSchema),
  steps: z.array(recipeStepSchema),
  variations: z.array(recipeVariationSchema).default([]),
  averageStars: z.number().nullable().default(null),
  ratingCount: z.number().int().default(0),
  ratings: z.array(recipeRatingSchema).default([]),
  myRating: recipeRatingSchema.nullable().default(null),
  seasonality: z.number().int().default(0),
});
```

- [ ] **Step 3: Add API function**

In `Frontend/src/api/recipes.ts`, add after `updateStep`:

```typescript
export async function setSeasonality(recipeId: string, seasonality: number) {
  await apiClient.put(`/api/recipes/${recipeId}/seasonality`, { seasonality });
}
```

- [ ] **Step 4: Create TanStack mutation hook**

```typescript
// Frontend/src/features/recipes/hooks/useSetSeasonality.ts
import { useMutation, useQueryClient } from "@tanstack/react-query";
import { setSeasonality } from "../../../api/recipes";

export function useSetSeasonality(recipeId: string) {
  const queryClient = useQueryClient();

  return useMutation({
    mutationFn: (seasonality: number) => setSeasonality(recipeId, seasonality),
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ["recipe", recipeId] });
    },
  });
}
```

- [ ] **Step 5: Add dropdown to RecipeDetailsPage**

In `Frontend/src/pages/recipes/RecipeDetailsPage.tsx`:

Add the import at the top:
```typescript
import { useSetSeasonality } from "../../features/recipes/hooks/useSetSeasonality";
```

Inside the component body, after the existing mutation hooks:
```typescript
const setSeasonalityMutation = useSetSeasonality(recipeId);
```

Add a new `<section>` after the ingredients/steps grid (before `<RatingSection>`). Place it in the two-column grid alongside the existing info, or as a standalone section. Insert it after the AddStepForm section:

```tsx
<section className="rounded-xl border bg-white p-5 sm:p-6">
  <div className="flex items-center justify-between">
    <h3 className="text-base font-medium sm:text-lg">{t('recipes.seasonality')}</h3>
    {setSeasonalityMutation.isPending && (
      <span className="text-sm text-slate-400">{t('common.loading')}</span>
    )}
  </div>
  <div className="mt-3">
    <select
      value={data.seasonality}
      disabled={setSeasonalityMutation.isPending}
      onChange={(e) => setSeasonalityMutation.mutate(Number(e.target.value))}
      className="rounded-lg border border-slate-300 px-3 py-2 text-sm focus:border-slate-500 focus:outline-none disabled:opacity-50"
    >
      {[0, 1, 2, 3, 4].map((s) => (
        <option key={s} value={s}>
          {t(`enums.season.${s}`)}
        </option>
      ))}
    </select>
  </div>
</section>
```

- [ ] **Step 6: Build and type-check**

```bash
cd Frontend && npm run build 2>&1 | tail -10
```

Expected: no TypeScript errors, build succeeds.

- [ ] **Step 7: Commit**

```bash
git add Frontend/src/features/recipes/schemas.ts \
        Frontend/src/api/recipes.ts \
        Frontend/src/features/recipes/hooks/useSetSeasonality.ts \
        Frontend/src/pages/recipes/RecipeDetailsPage.tsx \
        Frontend/src/locales/bg.json \
        Frontend/src/locales/en.json
git commit -m "feat(react): add recipe seasonality dropdown"
```

---

## Task 7: Angular frontend — DTO, client, UI, i18n

**Files:**
- Modify: `FrontendAngular/src/app/api/recipes.dto.ts`
- Modify: `FrontendAngular/src/app/api/recipes.client.ts`
- Modify: `FrontendAngular/src/app/features/recipes/recipes-details.ts`
- Modify: `FrontendAngular/src/app/features/recipes/recipes-details.html`
- Modify: `FrontendAngular/public/i18n/bg.json`
- Modify: `FrontendAngular/public/i18n/en.json`

- [ ] **Step 1: Add i18n keys (Angular)**

In `FrontendAngular/public/i18n/bg.json`, in the `"enums"` object, add:
```json
"season": {
  "0": "Всесезонна",
  "1": "Пролет",
  "2": "Лято",
  "3": "Есен",
  "4": "Зима"
}
```

And under `"recipes"`:
```json
"seasonality": "Сезонност"
```

In `FrontendAngular/public/i18n/en.json`:
```json
"season": {
  "0": "All Year",
  "1": "Spring",
  "2": "Summer",
  "3": "Autumn",
  "4": "Winter"
}
```

And under `"recipes"`:
```json
"seasonality": "Seasonality"
```

- [ ] **Step 2: Extend DTOs**

In `FrontendAngular/src/app/api/recipes.dto.ts`, add `readonly seasonality: number;` to `RecipeDto` (after `appropriateForMealTypes`):

```typescript
export interface RecipeDto {
  readonly id: string;
  readonly name: string;
  readonly ingredients: readonly IngredientDto[];
  readonly steps: readonly RecipeStepDto[];
  readonly variations?: readonly RecipeVariationDto[];
  readonly averageStars: number | null;
  readonly ratingCount: number;
  readonly ratings: readonly RecipeRatingDto[];
  readonly myRating: RecipeRatingDto | null;
  readonly imageUrl?: string | null;
  readonly difficultyLevel?: number | null;
  readonly recipeType: number;
  readonly origin: number;
  readonly mealsPerCook: number;
  readonly appropriateForMealTypes: readonly number[];
  readonly seasonality: number;
}
```

Also add `SetSeasonalityRequest` interface at the bottom of the file:
```typescript
export interface SetSeasonalityRequest {
  readonly seasonality: number;
}
```

- [ ] **Step 3: Add client method**

In `FrontendAngular/src/app/api/recipes.client.ts`, add the import for `SetSeasonalityRequest` and add the method after `setAppropriateFor`:

```typescript
setSeasonality(recipeId: string, payload: SetSeasonalityRequest): Observable<void> {
  return this.http.put<void>(`${API_BASE_URL}/api/recipes/${recipeId}/seasonality`, payload);
}
```

- [ ] **Step 4: Add signal and handler to RecipesDetails component**

In `FrontendAngular/src/app/features/recipes/recipes-details.ts`:

Add signal after `savingAppropriateFor`:
```typescript
protected readonly savingSeasonality = signal(false);
```

Add the `SEASONS` constant after `MEAL_TYPES`:
```typescript
protected readonly SEASONS = [
  { value: 0, labelKey: 'enums.season.0' },
  { value: 1, labelKey: 'enums.season.1' },
  { value: 2, labelKey: 'enums.season.2' },
  { value: 3, labelKey: 'enums.season.3' },
  { value: 4, labelKey: 'enums.season.4' },
];
```

Add the handler method after `onAppropriateForChange`:
```typescript
protected onSeasonalityChange(value: string): void {
  this.savingSeasonality.set(true);
  this.client
    .setSeasonality(this.id(), { seasonality: parseInt(value, 10) })
    .pipe(takeUntilDestroyed(this.destroyRef))
    .subscribe({
      next: () => { this.savingSeasonality.set(false); this.recipe.reload(); },
      error: () => this.savingSeasonality.set(false),
    });
}
```

- [ ] **Step 5: Add dropdown to template**

In `FrontendAngular/src/app/features/recipes/recipes-details.html`, find the section containing the recipe metadata dropdowns (the `<div class="flex flex-wrap gap-6">` block with `recipe-type`, `recipe-origin`, `meals-per-cook`, and `appropriateForLabel`). Add the seasonality dropdown at the end of that `<div>`, just before the closing `</div>` tag of the flex container:

```html
<div>
  <label for="seasonality" class="block text-xs font-medium text-gray-500 mb-1">{{ 'recipes.seasonality' | translate }}</label>
  <div class="flex items-center gap-2">
    <select
      id="seasonality"
      [value]="data.seasonality"
      [disabled]="savingSeasonality()"
      (change)="onSeasonalityChange($any($event.target).value)"
      class="rounded-lg border border-gray-300 px-3 py-2 text-sm focus:border-black focus:outline-none disabled:opacity-50"
    >
      @for (s of SEASONS; track s.value) {
        <option [value]="s.value">{{ s.labelKey | translate }}</option>
      }
    </select>
    @if (savingSeasonality()) {
      <span class="text-xs text-gray-400">{{ 'recipes.saving' | translate }}</span>
    }
  </div>
</div>
```

- [ ] **Step 6: Build Angular**

```bash
cd FrontendAngular && npm run build 2>&1 | tail -15
```

Expected: no TypeScript errors, build succeeds.

- [ ] **Step 7: Commit**

```bash
git add FrontendAngular/src/app/api/recipes.dto.ts \
        FrontendAngular/src/app/api/recipes.client.ts \
        FrontendAngular/src/app/features/recipes/recipes-details.ts \
        FrontendAngular/src/app/features/recipes/recipes-details.html \
        FrontendAngular/public/i18n/bg.json \
        FrontendAngular/public/i18n/en.json
git commit -m "feat(angular): add recipe seasonality dropdown"
```

---

## Task 8: Push to Azure

- [ ] **Step 1: Final build check**

```bash
dotnet build Backend/Recipes.sln -v quiet
cd Frontend && npm run build 2>&1 | tail -5
cd ../FrontendAngular && npm run build 2>&1 | tail -5
```

All three expected: success, no errors.

- [ ] **Step 2: Push**

```bash
git push origin main
```

CI/CD deploys backend (with auto-migration) and both static frontends to Azure.

---

## Spec Coverage Check

| Requirement | Task |
|---|---|
| Seasonality field on recipe (default AllYear) | Tasks 1, 2, 3, 4 |
| Can change to Summer / Spring / Autumn / Winter | Tasks 3, 4, 6, 7 |
| Dropdown in React frontend | Task 6 |
| Dropdown in Angular frontend | Task 7 |
| AI meal plan takes time of year into account | Task 5 |
| Both i18n locales (bg + en) | Tasks 6, 7 |
| EF Core migration for Azure SQL | Task 2 |

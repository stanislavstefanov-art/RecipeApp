# FL-1 Flutter Foundation Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ship an offline-first Flutter Android app (`/FrontendFlutter`) with sign-in and read-only recipes that sync from the existing .NET API through a new additive `GET /api/recipes/sync` endpoint.

**Architecture:** Backend gets `UpdatedAt` + app-managed `Version` on `Recipe` (stamped in `RecipesDbContext.SaveChanges*`), a read-only `IRecipeSyncReader`, and a `SyncRecipes` query slice. The Flutter app reads only from a per-user drift database; a pure-Dart `SyncEngine` pulls changes (`changedSince` watermark, `liveIds` deletions, `ids=` backfill) on a "ride an existing wake" schedule.

**Tech Stack:** .NET 10, EF Core, MediatR, FluentValidation, ErrorOr, xUnit/FluentAssertions/Testcontainers · Flutter 3.44 / Dart 3.12, flutter_riverpod 3, go_router, dio, drift, flutter_secure_storage, shared_preferences, cached_network_image, gen_l10n.

Spec: `Docs/specs/FL-1-flutter-foundation.md`.

**Deviations from spec (deliberate, recorded here):**
- Stamping lives in `RecipesDbContext.SaveChanges*` via a `RecipeSyncFieldsStamper` helper rather than a DI-registered `SaveChangesInterceptor`: the integration-test factory re-registers `AddDbContext` without interceptors, so an interceptor would silently not run there.
- New repository methods live on a separate `IRecipeSyncReader` (implemented by `RecipeRepository`) so the many hand-written `IRecipeRepository` fakes in tests don't need changing.
- `ids` semantics made explicit: no params → all; `changedSince` only → changed; `ids` only → just those; both → union.
- The engine's ports are `SyncResource` (remote fetch + local apply for one kind) and `SyncStateStore`, instead of separate `SyncApi`/`LocalStore`.
- ICU `select` keys in ARB use `v1`, `v2`… (identifier-safe) — call sites pass `'v$value'`.
- Login e-mail validation is lenient (`x@y`) so the seeded `demo@local` account can log in.

---

## File map

Backend (modify unless marked new):
- `Backend/src/Recipes.Domain/Entities/Recipe.cs` — `UpdatedAt`, `Version`
- `Backend/src/Recipes.Domain/Repositories/IRecipeSyncReader.cs` — new
- `Backend/src/Recipes.Infrastructure/Persistence/RecipeSyncFieldsStamper.cs` — new
- `Backend/src/Recipes.Infrastructure/Persistence/RecipesDbContext.cs` — TimeProvider + stamping
- `Backend/src/Recipes.Infrastructure/Persistence/RecipeRepository.cs` — implements `IRecipeSyncReader`
- `Backend/src/Recipes.Infrastructure/Persistence/Configurations/RecipeConfiguration.cs` — columns + index
- `Backend/src/Recipes.Infrastructure/DependencyInjection.cs` — `TimeProvider`, `IRecipeSyncReader`
- `Backend/src/Recipes.Infrastructure/Migrations/*_AddRecipeSyncFields.cs` — generated
- `Backend/src/Recipes.Application/Recipes/RecipeDtoMapper.cs` — new
- `Backend/src/Recipes.Application/Recipes/GetRecipe/GetRecipeQuery.cs`, `GetRecipeHandler.cs`
- `Backend/src/Recipes.Application/Recipes/SyncRecipes/{SyncRecipesQuery,SyncRecipesValidator,SyncRecipesHandler}.cs` — new
- `Backend/src/Recipes.Api/Endpoints/RecipesEndpoints.cs` — `/sync`
- `Backend/src/Recipes.Api/Properties/launchSettings.json` — `http-lan` profile
- Tests: `Backend/tests/Recipes.Application.Tests/Persistence/RecipeSyncFieldsStampingTests.cs`, `.../Recipes/SyncRecipes/{SyncRecipesHandlerTests,SyncRecipesValidatorTests}.cs`, `Backend/tests/Recipes.Api.Tests/Recipes/RecipesSyncEndpointTests.cs` — new

Flutter (`FrontendFlutter/`, all new):
- `pubspec.yaml`, `l10n.yaml`, `analysis_options.yaml`, `android/app/src/main/AndroidManifest.xml`, `android/app/src/debug/AndroidManifest.xml`
- `lib/main.dart`, `lib/app.dart`
- `lib/core/api/{api_exceptions,api_client,api_providers}.dart`
- `lib/core/auth/{session,session_storage,auth_api,auth_providers}.dart`
- `lib/core/db/{app_database,sync_state_table}.dart` (+ generated `app_database.g.dart`)
- `lib/core/sync/{sync_ports,sync_schedule,sync_engine,drift_sync_state_store,sync_providers,sync_status_text,sync_status_line,sync_lifecycle_trigger}.dart`
- `lib/core/settings/{app_settings,settings_providers}.dart`
- `lib/core/l10n/{app_en.arb,app_bg.arb,error_messages.dart}` (+ generated `app_localizations*.dart`)
- `lib/core/routing/router.dart`, `lib/core/theme/app_theme.dart`
- `lib/features/auth/{logic/auth_validators.dart,screens/login_screen.dart,screens/register_screen.dart}`
- `lib/features/recipes/api/{recipe_dto,recipes_sync_api}.dart`
- `lib/features/recipes/data/{recipe_tables,recipes_repository,recipes_sync_resource}.dart`
- `lib/features/recipes/logic/recipe_search.dart`, `lib/features/recipes/providers/recipes_providers.dart`
- `lib/features/recipes/screens/{recipe_list_screen,recipe_detail_screen}.dart`
- `lib/features/settings/screens/settings_screen.dart`
- `test/**` mirroring the above

Docs: `CLAUDE.md`, `Docs/adr/0003-flutter-android-frontend.md`.

---

## Part A — Backend

### Task 1: Sync fields on `Recipe` + stamping in `RecipesDbContext`

**Files:**
- Modify: `Backend/src/Recipes.Domain/Entities/Recipe.cs` (after `ImageUrl`)
- Create: `Backend/src/Recipes.Infrastructure/Persistence/RecipeSyncFieldsStamper.cs`
- Modify: `Backend/src/Recipes.Infrastructure/Persistence/RecipesDbContext.cs`
- Test: `Backend/tests/Recipes.Application.Tests/Persistence/RecipeSyncFieldsStampingTests.cs`

- [ ] **Step 1: Write the failing tests**

```csharp
using FluentAssertions;
using Microsoft.EntityFrameworkCore;
using Recipes.Application.Abstractions;
using Recipes.Domain.Entities;
using Recipes.Domain.Events;
using Recipes.Domain.Primitives;
using Recipes.Infrastructure.Persistence;

namespace Recipes.Application.Tests.Persistence;

public sealed class RecipeSyncFieldsStampingTests
{
    private static readonly DateTimeOffset T0 = new(2026, 12, 1, 10, 0, 0, TimeSpan.Zero);
    private readonly MutableTimeProvider _time = new(T0);
    private readonly string _dbName = Guid.NewGuid().ToString();

    [Fact]
    public async Task SaveChanges_NewRecipe_SetsVersionOneAndUpdatedAt()
    {
        var id = await SeedAsync();

        await using var db = NewContext();
        var recipe = await LoadAsync(db, id);

        recipe.Version.Should().Be(1);
        recipe.UpdatedAt.Should().Be(T0);
    }

    [Fact]
    public async Task SaveChanges_Rename_IncrementsVersionAndBumpsUpdatedAt()
    {
        var id = await SeedAsync();
        _time.Now = T0.AddHours(1);

        await using (var db = NewContext())
        {
            (await LoadAsync(db, id)).Rename("Better soup");
            await db.SaveChangesAsync();
        }

        await using var check = NewContext();
        var recipe = await LoadAsync(check, id);
        recipe.Version.Should().Be(2);
        recipe.UpdatedAt.Should().Be(T0.AddHours(1));
    }

    [Fact]
    public async Task SaveChanges_AddIngredient_BumpsRoot()
    {
        var id = await SeedAsync();
        _time.Now = T0.AddMinutes(5);

        await using (var db = NewContext())
        {
            (await LoadAsync(db, id)).AddIngredient("Salt", 1, "tsp");
            await db.SaveChangesAsync();
        }

        await using var check = NewContext();
        var recipe = await LoadAsync(check, id);
        recipe.Version.Should().Be(2);
        recipe.UpdatedAt.Should().Be(T0.AddMinutes(5));
    }

    [Fact]
    public async Task SaveChanges_RemoveIngredient_BumpsRoot()
    {
        var id = await SeedAsync(r => r.AddIngredient("Salt", 1, "tsp"));
        _time.Now = T0.AddMinutes(5);

        await using (var db = NewContext())
        {
            var recipe = await LoadAsync(db, id);
            recipe.RemoveIngredient(recipe.Ingredients.Single().Id);
            await db.SaveChangesAsync();
        }

        await using var check = NewContext();
        (await LoadAsync(check, id)).Version.Should().Be(2);
    }

    [Fact]
    public async Task SaveChanges_UpdateStep_BumpsRoot()
    {
        var id = await SeedAsync(r => r.AddStep("Boil water"));
        _time.Now = T0.AddMinutes(5);

        await using (var db = NewContext())
        {
            var recipe = await LoadAsync(db, id);
            recipe.UpdateStep(recipe.Steps.Single().Id, "Boil salted water");
            await db.SaveChangesAsync();
        }

        await using var check = NewContext();
        (await LoadAsync(check, id)).Version.Should().Be(2);
    }

    [Fact]
    public async Task SaveChanges_Rate_BumpsRoot()
    {
        var id = await SeedAsync();
        _time.Now = T0.AddMinutes(5);

        await using (var db = NewContext())
        {
            (await LoadAsync(db, id)).Rate(UserId.New(), 5, null, _time.Now);
            await db.SaveChangesAsync();
        }

        await using var check = NewContext();
        (await LoadAsync(check, id)).Version.Should().Be(2);
    }

    [Fact]
    public async Task SaveChanges_TwoChangesInOneSave_IncrementsOnce()
    {
        var id = await SeedAsync();

        await using (var db = NewContext())
        {
            var recipe = await LoadAsync(db, id);
            recipe.Rename("Other");
            recipe.AddStep("Serve");
            await db.SaveChangesAsync();
        }

        await using var check = NewContext();
        (await LoadAsync(check, id)).Version.Should().Be(2);
    }

    [Fact]
    public async Task SaveChanges_UnrelatedEntity_LeavesRecipeUntouched()
    {
        var id = await SeedAsync();
        _time.Now = T0.AddHours(3);

        await using (var db = NewContext())
        {
            _ = await LoadAsync(db, id);
            db.Households.Add(new Household("Other"));
            await db.SaveChangesAsync();
        }

        await using var check = NewContext();
        var recipe = await LoadAsync(check, id);
        recipe.Version.Should().Be(1);
        recipe.UpdatedAt.Should().Be(T0);
    }

    private RecipesDbContext NewContext() =>
        new(new DbContextOptionsBuilder<RecipesDbContext>().UseInMemoryDatabase(_dbName).Options,
            new NoOpDispatcher(),
            _time);

    private async Task<RecipeId> SeedAsync(Action<Recipe>? configure = null)
    {
        await using var db = NewContext();
        var recipe = new Recipe("Soup");
        configure?.Invoke(recipe);
        db.Recipes.Add(recipe);
        await db.SaveChangesAsync();
        return recipe.Id;
    }

    private static Task<Recipe> LoadAsync(RecipesDbContext db, RecipeId id) =>
        db.Recipes
            .Include(r => r.Ingredients)
            .Include(r => r.Steps)
            .Include(r => r.Ratings)
            .SingleAsync(r => r.Id == id);

    private sealed class MutableTimeProvider(DateTimeOffset now) : TimeProvider
    {
        public DateTimeOffset Now { get; set; } = now;
        public override DateTimeOffset GetUtcNow() => Now;
    }

    private sealed class NoOpDispatcher : IDomainEventDispatcher
    {
        public Task DispatchAsync(IReadOnlyList<IDomainEvent> events, CancellationToken cancellationToken = default)
            => Task.CompletedTask;
    }
}
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `dotnet test Backend/tests/Recipes.Application.Tests --filter RecipeSyncFieldsStampingTests`
Expected: build FAIL — `Recipe` has no `Version`/`UpdatedAt`; `RecipesDbContext` has no 3-arg constructor.

- [ ] **Step 3: Add the properties to `Recipe`** (after `public string? ImageUrl { get; private set; }`)

```csharp
    /// <summary>Last change to the recipe or anything inside it. Maintained by persistence, not by callers.</summary>
    public DateTimeOffset UpdatedAt { get; private set; }

    /// <summary>Starts at 1 and increments once per saved change to the aggregate. Maintained by persistence.</summary>
    public int Version { get; private set; }
```

- [ ] **Step 4: Create `RecipeSyncFieldsStamper.cs`**

```csharp
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.ChangeTracking;
using Recipes.Domain.Entities;
using Recipes.Domain.Primitives;

namespace Recipes.Infrastructure.Persistence;

/// <summary>
/// Stamps <see cref="Recipe.UpdatedAt"/> and <see cref="Recipe.Version"/> on every recipe whose
/// aggregate (the recipe itself or any child) changed in this SaveChanges. Feeds the mobile sync.
/// </summary>
internal static class RecipeSyncFieldsStamper
{
    public static void Stamp(ChangeTracker tracker, DateTimeOffset now)
    {
        var entries = tracker.Entries().ToList();
        var touched = new HashSet<RecipeId>();

        foreach (var entry in entries)
        {
            if (entry.State is not (EntityState.Added or EntityState.Modified or EntityState.Deleted))
            {
                continue;
            }

            switch (entry.Entity)
            {
                case Recipe recipe when entry.State != EntityState.Deleted:
                    touched.Add(recipe.Id);
                    break;
                case RecipeIngredient ingredient:
                    touched.Add(ingredient.RecipeId);
                    break;
                case RecipeStep step:
                    touched.Add(step.RecipeId);
                    break;
                case RecipeRating rating:
                    touched.Add(rating.RecipeId);
                    break;
                case RecipeVariation variation:
                    touched.Add(variation.RecipeId);
                    break;
                case RecipeVariationIngredientOverride ingredientOverride:
                    var owner = entries
                        .Select(e => e.Entity)
                        .OfType<RecipeVariation>()
                        .FirstOrDefault(v => v.Id == ingredientOverride.RecipeVariationId);
                    if (owner is not null)
                    {
                        touched.Add(owner.RecipeId);
                    }
                    break;
            }
        }

        if (touched.Count == 0)
        {
            return;
        }

        foreach (var entry in tracker.Entries<Recipe>().ToList())
        {
            if (entry.State == EntityState.Deleted || !touched.Contains(entry.Entity.Id))
            {
                continue;
            }

            entry.Property(r => r.UpdatedAt).CurrentValue = now;
            entry.Property(r => r.Version).CurrentValue = entry.State == EntityState.Added
                ? 1
                : entry.Property(r => r.Version).OriginalValue + 1;
        }
    }
}
```

- [ ] **Step 5: Wire it into `RecipesDbContext`**

Replace the constructor and add the two overrides (keep the existing `SaveChangesAsync(CancellationToken)` override — its `base.SaveChangesAsync(cancellationToken)` call routes through the `bool` overload below):

```csharp
    private readonly IDomainEventDispatcher _dispatcher;
    private readonly TimeProvider _time;

    public RecipesDbContext(
        DbContextOptions<RecipesDbContext> options,
        IDomainEventDispatcher dispatcher,
        TimeProvider? time = null)
        : base(options)
    {
        _dispatcher = dispatcher;
        _time = time ?? TimeProvider.System;
    }
```

```csharp
    public override int SaveChanges(bool acceptAllChangesOnSuccess)
    {
        RecipeSyncFieldsStamper.Stamp(ChangeTracker, _time.GetUtcNow());
        return base.SaveChanges(acceptAllChangesOnSuccess);
    }

    public override Task<int> SaveChangesAsync(bool acceptAllChangesOnSuccess, CancellationToken cancellationToken = default)
    {
        RecipeSyncFieldsStamper.Stamp(ChangeTracker, _time.GetUtcNow());
        return base.SaveChangesAsync(acceptAllChangesOnSuccess, cancellationToken);
    }
```

- [ ] **Step 6: Run tests to verify they pass**

Run: `dotnet test Backend/tests/Recipes.Application.Tests --filter RecipeSyncFieldsStampingTests`
Expected: 8 passed.

- [ ] **Step 7: Commit**

```bash
git add Backend/src/Recipes.Domain/Entities/Recipe.cs Backend/src/Recipes.Infrastructure/Persistence/RecipeSyncFieldsStamper.cs Backend/src/Recipes.Infrastructure/Persistence/RecipesDbContext.cs Backend/tests/Recipes.Application.Tests/Persistence/RecipeSyncFieldsStampingTests.cs
git commit -m "feat(sync): stamp Recipe UpdatedAt and Version on every aggregate change"
```

### Task 2: EF configuration + migration `AddRecipeSyncFields`

**Files:**
- Modify: `Backend/src/Recipes.Infrastructure/Persistence/Configurations/RecipeConfiguration.cs` (after `ImageUrl`)
- Create (generated): `Backend/src/Recipes.Infrastructure/Migrations/*_AddRecipeSyncFields*.cs`

- [ ] **Step 1: Map the columns**

```csharp
        builder.Property(r => r.UpdatedAt)
            .IsRequired()
            .HasDefaultValueSql("SYSDATETIMEOFFSET()");

        builder.Property(r => r.Version)
            .IsRequired()
            .HasDefaultValue(1);

        builder.HasIndex(r => r.UpdatedAt);
```

- [ ] **Step 2: Generate the migration**

Run: `dotnet ef migrations add AddRecipeSyncFields --project Backend/src/Recipes.Infrastructure --startup-project Backend/src/Recipes.Api`
Expected: `Done.` and a migration whose `Up` adds `UpdatedAt` (`datetimeoffset`, default `SYSDATETIMEOFFSET()`) and `Version` (`int`, default `1`) to `Recipes` plus `IX_Recipes_UpdatedAt`, and whose `Down` drops them. Open the file and confirm nothing else is in it.

- [ ] **Step 3: Build and run unit tests**

Run: `dotnet build Backend/Recipes.sln` then `dotnet test Backend/tests/Recipes.Application.Tests`
Expected: build succeeds; all tests pass.

- [ ] **Step 4: Commit**

```bash
git add Backend/src/Recipes.Infrastructure/Persistence/Configurations/RecipeConfiguration.cs Backend/src/Recipes.Infrastructure/Migrations
git commit -m "feat(sync): add AddRecipeSyncFields migration"
```

### Task 3: Shared `RecipeDtoMapper`, `RecipeDto.UpdatedAt/Version`

**Files:**
- Create: `Backend/src/Recipes.Application/Recipes/RecipeDtoMapper.cs`
- Modify: `Backend/src/Recipes.Application/Recipes/GetRecipe/GetRecipeQuery.cs`, `GetRecipeHandler.cs`

- [ ] **Step 1: Append optional fields to `RecipeDto`** (other call sites — critique, scale, batch — keep compiling):

```csharp
    IReadOnlyList<int> AppropriateForMealTypes,
    int Seasonality,
    DateTimeOffset UpdatedAt = default,
    int Version = 0);
```

- [ ] **Step 2: Create the mapper**

```csharp
using Recipes.Application.Recipes.GetRecipe;
using Recipes.Domain.Entities;
using Recipes.Domain.Primitives;

namespace Recipes.Application.Recipes;

/// <summary>Single Recipe → RecipeDto mapping shared by GetRecipe and SyncRecipes so they cannot drift.</summary>
public static class RecipeDtoMapper
{
    public static RecipeDto ToDto(Recipe recipe, UserId currentUserId)
    {
        var ratingDtos = recipe.Ratings
            .OrderByDescending(r => r.CreatedAt)
            .Select(r => new RecipeRatingDto(r.Id.Value, r.UserId.Value, r.Stars, r.Comment, r.CreatedAt, r.UpdatedAt))
            .ToList();
        var myRating = ratingDtos.FirstOrDefault(r => r.UserId == currentUserId.Value);

        return new RecipeDto(
            recipe.Id.Value,
            recipe.Name.Value,
            recipe.Ingredients.Select(i => new IngredientDto(i.Id.Value, i.Name, i.Quantity, i.Unit)).ToList(),
            recipe.Steps.OrderBy(s => s.Order).Select(s => new RecipeStepDto(s.Id.Value, s.Order, s.Instruction)).ToList(),
            recipe.AverageStars,
            recipe.RatingCount,
            ratingDtos,
            myRating,
            recipe.ImageUrl,
            recipe.Difficulty.HasValue ? (int)recipe.Difficulty.Value : null,
            (int)recipe.RecipeType,
            (int)recipe.Origin,
            recipe.MealsPerCook,
            recipe.AppropriateForMealTypes.Select(m => (int)m).ToList(),
            (int)recipe.Seasonality,
            recipe.UpdatedAt,
            recipe.Version);
    }
}
```

- [ ] **Step 3: Use it in `GetRecipeHandler`** — replace everything from `var myUserId = _currentUser.UserId;` to the end of the `return new RecipeDto(...)` with:

```csharp
        return RecipeDtoMapper.ToDto(recipe, _currentUser.UserId);
```

- [ ] **Step 4: Build + test**

Run: `dotnet build Backend/Recipes.sln` then `dotnet test Backend/tests/Recipes.Application.Tests`
Expected: success, all green.

- [ ] **Step 5: Commit**

```bash
git add Backend/src/Recipes.Application/Recipes
git commit -m "refactor(recipes): extract RecipeDtoMapper and expose UpdatedAt/Version"
```

### Task 4: `IRecipeSyncReader` + repository implementation + DI

**Files:**
- Create: `Backend/src/Recipes.Domain/Repositories/IRecipeSyncReader.cs`
- Modify: `Backend/src/Recipes.Infrastructure/Persistence/RecipeRepository.cs`, `Backend/src/Recipes.Infrastructure/DependencyInjection.cs`

- [ ] **Step 1: Create the interface**

```csharp
using Recipes.Domain.Entities;
using Recipes.Domain.Primitives;

namespace Recipes.Domain.Repositories;

/// <summary>Read side used by the mobile sync. Results are untracked.</summary>
public interface IRecipeSyncReader
{
    /// <summary>Id and household of every recipe — cheap; scoping is applied by the caller.</summary>
    Task<IReadOnlyList<RecipeSyncIndexEntry>> GetSyncIndexAsync(CancellationToken cancellationToken = default);

    /// <summary>Recipes changed after <paramref name="changedSince"/> (all when null), with ingredients, steps and ratings.</summary>
    Task<IReadOnlyList<Recipe>> GetChangedWithDetailsAsync(DateTimeOffset? changedSince, CancellationToken cancellationToken = default);

    /// <summary>The given recipes with ingredients, steps and ratings.</summary>
    Task<IReadOnlyList<Recipe>> GetByIdsWithDetailsAsync(IReadOnlyCollection<RecipeId> ids, CancellationToken cancellationToken = default);
}

public sealed record RecipeSyncIndexEntry(RecipeId Id, HouseholdId? HouseholdId);
```

- [ ] **Step 2: Implement on `RecipeRepository`** — change the declaration to `public sealed class RecipeRepository : IRecipeRepository, IRecipeSyncReader` and add:

```csharp
    public async Task<IReadOnlyList<RecipeSyncIndexEntry>> GetSyncIndexAsync(CancellationToken cancellationToken = default)
    {
        var rows = await _db.Recipes
            .AsNoTracking()
            .Select(r => new { r.Id, r.HouseholdId })
            .ToListAsync(cancellationToken);
        return rows.Select(r => new RecipeSyncIndexEntry(r.Id, r.HouseholdId)).ToList();
    }

    public async Task<IReadOnlyList<Recipe>> GetChangedWithDetailsAsync(
        DateTimeOffset? changedSince,
        CancellationToken cancellationToken = default)
    {
        var query = WithDetails();
        if (changedSince is { } since)
        {
            query = query.Where(r => r.UpdatedAt > since);
        }
        return await query.ToListAsync(cancellationToken);
    }

    public async Task<IReadOnlyList<Recipe>> GetByIdsWithDetailsAsync(
        IReadOnlyCollection<RecipeId> ids,
        CancellationToken cancellationToken = default)
    {
        if (ids.Count == 0)
        {
            return [];
        }
        var idList = ids.ToList();
        return await WithDetails().Where(r => idList.Contains(r.Id)).ToListAsync(cancellationToken);
    }

    private IQueryable<Recipe> WithDetails() => _db.Recipes
        .AsNoTracking()
        .AsSplitQuery()
        .Include(r => r.Ingredients)
        .Include(r => r.Steps)
        .Include(r => r.Ratings);
```

- [ ] **Step 3: Register in `DependencyInjection.cs`** — after `services.AddScoped<IRecipeRepository, RecipeRepository>();`:

```csharp
        services.AddScoped<IRecipeSyncReader, RecipeRepository>();
        services.TryAddSingleton(TimeProvider.System);
```

Add `using Microsoft.Extensions.DependencyInjection.Extensions;` if missing.

- [ ] **Step 4: Build**

Run: `dotnet build Backend/Recipes.sln`
Expected: success. (Behaviour is covered by the endpoint integration test in Task 6.)

- [ ] **Step 5: Commit**

```bash
git add Backend/src/Recipes.Domain/Repositories/IRecipeSyncReader.cs Backend/src/Recipes.Infrastructure/Persistence/RecipeRepository.cs Backend/src/Recipes.Infrastructure/DependencyInjection.cs
git commit -m "feat(sync): add IRecipeSyncReader for changed-since and by-id recipe reads"
```

### Task 5: `SyncRecipes` query slice

**Files:**
- Create: `Backend/src/Recipes.Application/Recipes/SyncRecipes/SyncRecipesQuery.cs`, `SyncRecipesValidator.cs`, `SyncRecipesHandler.cs`
- Test: `Backend/tests/Recipes.Application.Tests/Recipes/SyncRecipes/SyncRecipesValidatorTests.cs`, `SyncRecipesHandlerTests.cs`

- [ ] **Step 1: Write failing validator tests**

```csharp
using FluentAssertions;
using Recipes.Application.Recipes.SyncRecipes;

namespace Recipes.Application.Tests.Recipes.SyncRecipes;

public sealed class SyncRecipesValidatorTests
{
    private static readonly DateTimeOffset Now = new(2026, 12, 6, 12, 0, 0, TimeSpan.Zero);
    private readonly SyncRecipesValidator _validator = new(new FixedTimeProvider(Now));

    [Fact]
    public void Validate_NoParameters_IsValid()
    {
        _validator.Validate(new SyncRecipesQuery(null, null)).IsValid.Should().BeTrue();
    }

    [Fact]
    public void Validate_ChangedSinceWithinSkew_IsValid()
    {
        _validator.Validate(new SyncRecipesQuery(Now.AddMinutes(4), null)).IsValid.Should().BeTrue();
    }

    [Fact]
    public void Validate_ChangedSinceInFuture_IsInvalid()
    {
        _validator.Validate(new SyncRecipesQuery(Now.AddMinutes(10), null)).IsValid.Should().BeFalse();
    }

    [Fact]
    public void Validate_TooManyIds_IsInvalid()
    {
        var ids = Enumerable.Range(0, 201).Select(_ => Guid.NewGuid()).ToList();

        _validator.Validate(new SyncRecipesQuery(null, ids)).IsValid.Should().BeFalse();
    }

    [Fact]
    public void Validate_EmptyGuid_IsInvalid()
    {
        _validator.Validate(new SyncRecipesQuery(null, [Guid.Empty])).IsValid.Should().BeFalse();
    }

    private sealed class FixedTimeProvider(DateTimeOffset now) : TimeProvider
    {
        public override DateTimeOffset GetUtcNow() => now;
    }
}
```

- [ ] **Step 2: Write failing handler tests**

```csharp
using FluentAssertions;
using Recipes.Application.Common;
using Recipes.Application.Recipes.SyncRecipes;
using Recipes.Domain.Entities;
using Recipes.Domain.Primitives;
using Recipes.Domain.Repositories;

namespace Recipes.Application.Tests.Recipes.SyncRecipes;

public sealed class SyncRecipesHandlerTests
{
    private static readonly DateTimeOffset Now = new(2026, 12, 6, 12, 0, 0, TimeSpan.Zero);
    private readonly HouseholdId _mine = HouseholdId.New();
    private readonly HouseholdId _theirs = HouseholdId.New();

    [Fact]
    public async Task Handle_NoParameters_ReturnsVisibleRecipesAndLiveIds()
    {
        var soup = new Recipe("Soup", _mine);
        var foreign = new Recipe("Foreign", _theirs);
        var handler = CreateHandler([soup, foreign], changed: [soup, foreign]);

        var result = await handler.Handle(new SyncRecipesQuery(null, null), CancellationToken.None);

        result.IsError.Should().BeFalse();
        result.Value.ServerTime.Should().Be(Now);
        result.Value.Items.Select(i => i.Id).Should().Equal(soup.Id.Value);
        result.Value.LiveIds.Should().Equal(soup.Id.Value);
    }

    [Fact]
    public async Task Handle_IdsOnly_ReturnsOnlyRequestedVisibleRecipes()
    {
        var soup = new Recipe("Soup", _mine);
        var salad = new Recipe("Salad", _mine);
        var foreign = new Recipe("Foreign", _theirs);
        var handler = CreateHandler([soup, salad, foreign], changed: [soup, salad, foreign]);

        var result = await handler.Handle(
            new SyncRecipesQuery(null, [salad.Id.Value, foreign.Id.Value]),
            CancellationToken.None);

        result.Value.Items.Select(i => i.Id).Should().Equal(salad.Id.Value);
        result.Value.LiveIds.Should().BeEquivalentTo([soup.Id.Value, salad.Id.Value]);
    }

    [Fact]
    public async Task Handle_ChangedSinceAndIds_ReturnsUnionWithoutDuplicates()
    {
        var soup = new Recipe("Soup", _mine);
        var salad = new Recipe("Salad", _mine);
        var handler = CreateHandler([soup, salad], changed: [soup]);

        var result = await handler.Handle(
            new SyncRecipesQuery(Now.AddDays(-1), [soup.Id.Value, salad.Id.Value]),
            CancellationToken.None);

        result.Value.Items.Select(i => i.Id).Should().BeEquivalentTo([soup.Id.Value, salad.Id.Value]);
    }

    private SyncRecipesHandler CreateHandler(IReadOnlyList<Recipe> all, IReadOnlyList<Recipe> changed) =>
        new(new FakeSyncReader(all, changed), new FakeCurrentUser([_mine]), new FixedTimeProvider(Now));

    private sealed class FakeSyncReader(IReadOnlyList<Recipe> all, IReadOnlyList<Recipe> changed) : IRecipeSyncReader
    {
        public Task<IReadOnlyList<RecipeSyncIndexEntry>> GetSyncIndexAsync(CancellationToken cancellationToken = default)
            => Task.FromResult<IReadOnlyList<RecipeSyncIndexEntry>>(
                all.Select(r => new RecipeSyncIndexEntry(r.Id, r.HouseholdId)).ToList());

        public Task<IReadOnlyList<Recipe>> GetChangedWithDetailsAsync(DateTimeOffset? changedSince, CancellationToken cancellationToken = default)
            => Task.FromResult(changed);

        public Task<IReadOnlyList<Recipe>> GetByIdsWithDetailsAsync(IReadOnlyCollection<RecipeId> ids, CancellationToken cancellationToken = default)
            => Task.FromResult<IReadOnlyList<Recipe>>(all.Where(r => ids.Contains(r.Id)).ToList());
    }

    private sealed class FakeCurrentUser(IReadOnlyList<HouseholdId> households) : ICurrentUser
    {
        public UserId UserId { get; } = UserId.New();
        public Task<IReadOnlyList<HouseholdId>> GetHouseholdIdsAsync(CancellationToken ct) => Task.FromResult(households);
        public void InvalidateHouseholdCache() { }
    }

    private sealed class FixedTimeProvider(DateTimeOffset now) : TimeProvider
    {
        public override DateTimeOffset GetUtcNow() => now;
    }
}
```

- [ ] **Step 3: Run to verify failure**

Run: `dotnet test Backend/tests/Recipes.Application.Tests --filter SyncRecipes`
Expected: build FAIL — `SyncRecipesQuery` etc. not found.

- [ ] **Step 4: Implement the query + DTO**

`SyncRecipesQuery.cs`:

```csharp
using ErrorOr;
using MediatR;
using Recipes.Application.Recipes.GetRecipe;

namespace Recipes.Application.Recipes.SyncRecipes;

/// <summary>
/// Mobile sync pull. No parameters → all visible recipes; <see cref="ChangedSince"/> only → those changed after it;
/// <see cref="Ids"/> only → just those; both → union.
/// </summary>
public sealed record SyncRecipesQuery(DateTimeOffset? ChangedSince, IReadOnlyList<Guid>? Ids)
    : IRequest<ErrorOr<RecipeSyncDto>>;

public sealed record RecipeSyncDto(
    DateTimeOffset ServerTime,
    IReadOnlyList<RecipeDto> Items,
    IReadOnlyList<Guid> LiveIds);
```

`SyncRecipesValidator.cs`:

```csharp
using FluentValidation;

namespace Recipes.Application.Recipes.SyncRecipes;

public sealed class SyncRecipesValidator : AbstractValidator<SyncRecipesQuery>
{
    public const int MaxIds = 200;
    private static readonly TimeSpan AllowedClockSkew = TimeSpan.FromMinutes(5);

    public SyncRecipesValidator(TimeProvider time)
    {
        RuleFor(x => x.ChangedSince)
            .Must(since => since is null || since <= time.GetUtcNow() + AllowedClockSkew)
            .WithMessage("changedSince must not be in the future.");

        RuleFor(x => x.Ids)
            .Must(ids => ids is null || ids.Count <= MaxIds)
            .WithMessage($"At most {MaxIds} ids per request.");

        RuleForEach(x => x.Ids).NotEmpty();
    }
}
```

`SyncRecipesHandler.cs`:

```csharp
using ErrorOr;
using MediatR;
using Recipes.Application.Common;
using Recipes.Domain.Entities;
using Recipes.Domain.Primitives;
using Recipes.Domain.Repositories;

namespace Recipes.Application.Recipes.SyncRecipes;

public sealed class SyncRecipesHandler : IRequestHandler<SyncRecipesQuery, ErrorOr<RecipeSyncDto>>
{
    private readonly IRecipeSyncReader _reader;
    private readonly ICurrentUser _currentUser;
    private readonly TimeProvider _time;

    public SyncRecipesHandler(IRecipeSyncReader reader, ICurrentUser currentUser, TimeProvider time)
    {
        _reader = reader;
        _currentUser = currentUser;
        _time = time;
    }

    public async Task<ErrorOr<RecipeSyncDto>> Handle(SyncRecipesQuery request, CancellationToken cancellationToken)
    {
        // Captured before reading: a change committed while we read is picked up next time, never lost.
        var serverTime = _time.GetUtcNow();

        var householdIds = (await _currentUser.GetHouseholdIdsAsync(cancellationToken)).ToHashSet();
        var index = await _reader.GetSyncIndexAsync(cancellationToken);
        var visible = index
            .Where(e => e.HouseholdId.HasValue && householdIds.Contains(e.HouseholdId.Value))
            .Select(e => e.Id)
            .ToHashSet();

        var requestedIds = (request.Ids ?? [])
            .Select(RecipeId.From)
            .Where(visible.Contains)
            .ToList();

        var onlyIds = request.ChangedSince is null && request.Ids is { Count: > 0 };
        IReadOnlyList<Recipe> changed = onlyIds
            ? []
            : await _reader.GetChangedWithDetailsAsync(request.ChangedSince, cancellationToken);
        var byId = await _reader.GetByIdsWithDetailsAsync(requestedIds, cancellationToken);

        var items = changed
            .Concat(byId)
            .Where(r => visible.Contains(r.Id))
            .DistinctBy(r => r.Id)
            .OrderBy(r => r.Name.Value)
            .Select(r => RecipeDtoMapper.ToDto(r, _currentUser.UserId))
            .ToList();

        return new RecipeSyncDto(serverTime, items, visible.Select(id => id.Value).ToList());
    }
}
```

- [ ] **Step 5: Run tests**

Run: `dotnet test Backend/tests/Recipes.Application.Tests --filter SyncRecipes`
Expected: 8 passed.

- [ ] **Step 6: Commit**

```bash
git add Backend/src/Recipes.Application/Recipes/SyncRecipes Backend/tests/Recipes.Application.Tests/Recipes/SyncRecipes
git commit -m "feat(sync): add SyncRecipes query slice for mobile pulls"
```

### Task 6: `GET /api/recipes/sync` endpoint + integration test

**Files:**
- Modify: `Backend/src/Recipes.Api/Endpoints/RecipesEndpoints.cs` (after the `MapGet("/")` list endpoint)
- Test: `Backend/tests/Recipes.Api.Tests/Recipes/RecipesSyncEndpointTests.cs`

- [ ] **Step 1: Write the failing integration test**

```csharp
using System.Net;
using System.Net.Http.Json;
using FluentAssertions;
using Recipes.Api.Tests.Infrastructure;
using Recipes.Application.Recipes.CreateRecipe;
using Recipes.Application.Recipes.SyncRecipes;

namespace Recipes.Api.Tests.Recipes;

[Trait("Category", "Docker")]
public sealed class RecipesSyncEndpointTests(IntegrationTestWebApplicationFactory factory)
    : IClassFixture<IntegrationTestWebApplicationFactory>
{
    private readonly HttpClient _client = factory.CreateAuthenticatedClient();
    private readonly Guid _householdId = factory.TestHousehold.Id.Value;

    [Fact]
    public async Task Sync_FullThenIncremental_ReturnsOnlyChangesAndTracksDeletes()
    {
        var created = await CreateRecipeAsync("Sync soup");

        var full = await SyncAsync("");
        full.Items.Should().Contain(i => i.Id == created);
        full.Items.Single(i => i.Id == created).Version.Should().Be(1);
        full.LiveIds.Should().Contain(created);

        var quiet = await SyncAsync($"?changedSince={Uri.EscapeDataString(full.ServerTime.ToString("O"))}");
        quiet.Items.Should().NotContain(i => i.Id == created);
        quiet.LiveIds.Should().Contain(created);

        var add = await _client.PostAsJsonAsync($"/api/recipes/{created}/ingredients", new { Name = "Salt", Quantity = 1, Unit = "tsp" });
        add.IsSuccessStatusCode.Should().BeTrue();
        var changed = await SyncAsync($"?changedSince={Uri.EscapeDataString(quiet.ServerTime.ToString("O"))}");
        var item = changed.Items.Single(i => i.Id == created);
        item.Version.Should().Be(2);
        item.Ingredients.Should().ContainSingle(i => i.Name == "Salt");

        var byId = await SyncAsync($"?ids={created}");
        byId.Items.Select(i => i.Id).Should().Equal(created);

        (await _client.DeleteAsync($"/api/recipes/{created}")).IsSuccessStatusCode.Should().BeTrue();
        var afterDelete = await SyncAsync($"?changedSince={Uri.EscapeDataString(changed.ServerTime.ToString("O"))}");
        afterDelete.LiveIds.Should().NotContain(created);
    }

    [Fact]
    public async Task Sync_FutureChangedSince_Returns400()
    {
        var future = Uri.EscapeDataString(DateTimeOffset.UtcNow.AddHours(1).ToString("O"));

        var response = await _client.GetAsync($"/api/recipes/sync?changedSince={future}");

        response.StatusCode.Should().Be(HttpStatusCode.BadRequest);
    }

    private async Task<Guid> CreateRecipeAsync(string name)
    {
        var response = await _client.PostAsJsonAsync("/api/recipes", new { Name = name, HouseholdId = _householdId });
        response.StatusCode.Should().Be(HttpStatusCode.Created);
        return (await response.Content.ReadFromJsonAsync<CreateRecipeResponse>())!.Id;
    }

    private async Task<RecipeSyncDto> SyncAsync(string query)
    {
        var response = await _client.GetAsync($"/api/recipes/sync{query}");
        response.StatusCode.Should().Be(HttpStatusCode.OK);
        return (await response.Content.ReadFromJsonAsync<RecipeSyncDto>())!;
    }
}
```

- [ ] **Step 2: Add the endpoint** (add `using Microsoft.AspNetCore.Mvc;` and `using Recipes.Application.Recipes.SyncRecipes;`)

```csharp
        group.MapGet("/sync", async (DateTimeOffset? changedSince, [FromQuery] Guid[]? ids, ISender sender, CancellationToken ct) =>
        {
            var result = await sender.Send(new SyncRecipesQuery(changedSince, ids), ct);
            return result.ToHttpResult(sync => Results.Ok(sync));
        });
```

- [ ] **Step 3: Run the integration test (needs Docker)**

Run: `dotnet test Backend/tests/Recipes.Api.Tests --filter RecipesSyncEndpointTests`
Expected: 2 passed. If Docker is not available, record that in the verification note and rely on Step 4 + the manual check in Task 24.

- [ ] **Step 4: Manual smoke test against mock mode**

Run the API (`dotnet run --project Backend/src/Recipes.Api`), log in as `demo@local`/`demo1234` via `POST /api/auth/login`, then `GET /api/recipes/sync` with the bearer token. Expected: `200` with `serverTime`, ~10 `items` each carrying `version: 1`, and matching `liveIds`.

- [ ] **Step 5: Full backend suite + commit**

Run: `dotnet test Backend/Recipes.sln` → all green (Docker-category tests may be skipped without Docker).

```bash
git add Backend/src/Recipes.Api/Endpoints/RecipesEndpoints.cs Backend/tests/Recipes.Api.Tests/Recipes/RecipesSyncEndpointTests.cs
git commit -m "feat(sync): expose GET /api/recipes/sync"
```

### Task 7: LAN launch profile

**Files:** Modify `Backend/src/Recipes.Api/Properties/launchSettings.json`

- [ ] **Step 1:** Add a profile next to the existing `http` profile, copying its `environmentVariables`, with `"applicationUrl": "http://0.0.0.0:5106"` and name `http-lan`. Usage: `dotnet run --project Backend/src/Recipes.Api --launch-profile http-lan`; the phone then uses `--dart-define=API_BASE_URL=http://<pc-lan-ip>:5106`.
- [ ] **Step 2:** Commit: `git commit -am "chore(api): add http-lan launch profile for physical-device testing"`

---

## Part B — Flutter app

All commands run from `FrontendFlutter/` unless stated.

### Task 8: Scaffold

- [ ] **Step 1: Create the project** (from repo root)

```bash
flutter create --org com.stanislavstefanov --project-name recipes_flutter --platforms android FrontendFlutter
```

- [ ] **Step 2: Add dependencies**

```bash
flutter pub add flutter_riverpod go_router dio drift drift_flutter path_provider flutter_secure_storage shared_preferences cached_network_image intl:any "flutter_localizations:{\"sdk\":\"flutter\"}"
flutter pub add --dev drift_dev build_runner mocktail
```

- [ ] **Step 3: Enable codegen for l10n** — in `pubspec.yaml` under `flutter:` add `generate: true`. Create `l10n.yaml`:

```yaml
arb-dir: lib/core/l10n
template-arb-file: app_en.arb
output-localization-file: app_localizations.dart
output-dir: lib/core/l10n
nullable-getter: false
```

- [ ] **Step 4: Lints** — replace `analysis_options.yaml`:

```yaml
include: package:flutter_lints/flutter.yaml

analyzer:
  exclude:
    - "**/*.g.dart"
    - "lib/core/l10n/app_localizations*.dart"

linter:
  rules:
    prefer_single_quotes: true
    always_declare_return_types: true
    avoid_print: true
```

- [ ] **Step 5:** Delete `test/widget_test.dart` (template counter test). Replace `lib/main.dart` with a placeholder `void main() {}` until Task 19.
- [ ] **Step 6: Android manifest** — in `android/app/src/main/AndroidManifest.xml` add `<uses-permission android:name="android.permission.INTERNET"/>` above `<application>` (release builds need it; the template only declares it for debug/profile). Create `android/app/src/debug/AndroidManifest.xml` (merge with existing if present):

```xml
<manifest xmlns:android="http://schemas.android.com/apk/res/android"
    xmlns:tools="http://schemas.android.com/tools">
    <uses-permission android:name="android.permission.INTERNET"/>
    <!-- Debug only: the local API runs over plain HTTP. Release builds stay HTTPS-only. -->
    <application android:usesCleartextTraffic="true" tools:replace="android:usesCleartextTraffic"/>
</manifest>
```

Set the app label in the main manifest: `android:label="Рецепти"`.

- [ ] **Step 7: Verify + commit** — `flutter analyze` → `No issues found!`

```bash
git add FrontendFlutter
git commit -m "feat(flutter): scaffold FrontendFlutter Android app"
```

### Task 9: Localization (bg default, en) + parity test

**Files:** Create `lib/core/l10n/app_en.arb`, `lib/core/l10n/app_bg.arb`; Test `test/core/l10n/arb_parity_test.dart`

- [ ] **Step 1: Write the failing parity test**

```dart
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

Set<String> _keys(String path) {
  final map = jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
  return map.keys.where((k) => !k.startsWith('@')).toSet();
}

void main() {
  test('bg and en ARB files define the same keys', () {
    final en = _keys('lib/core/l10n/app_en.arb');
    final bg = _keys('lib/core/l10n/app_bg.arb');

    expect(en.difference(bg), isEmpty, reason: 'missing in bg');
    expect(bg.difference(en), isEmpty, reason: 'missing in en');
  });
}
```

Run: `flutter test test/core/l10n/arb_parity_test.dart` → FAIL (files missing).

- [ ] **Step 2: Create `app_en.arb`**

```json
{
  "@@locale": "en",
  "appTitle": "Recipes",
  "navRecipes": "Recipes",
  "navSettings": "Settings",
  "commonLoading": "Loading…",
  "commonError": "Error",
  "commonRetry": "Retry",
  "authSignIn": "Sign in",
  "authSignUp": "Sign up",
  "authEmail": "Email",
  "authPassword": "Password",
  "authDisplayName": "Display name",
  "authNoAccount": "Don't have an account?",
  "authHaveAccount": "Already have an account?",
  "authWelcomeBack": "Welcome back",
  "authWelcome": "Create your account",
  "authLogout": "Log out",
  "validationRequired": "This field is required.",
  "validationEmail": "Please enter a valid email address.",
  "validationMinLength": "Minimum length is {min} characters.",
  "@validationMinLength": { "placeholders": { "min": { "type": "int" } } },
  "validationMaxLength": "Maximum length is {max} characters.",
  "@validationMaxLength": { "placeholders": { "max": { "type": "int" } } },
  "validationPasswordLetter": "Password must contain at least one letter.",
  "validationPasswordDigit": "Password must contain at least one digit.",
  "recipesTitle": "Recipes",
  "recipesNoRecipes": "No recipes yet.",
  "recipesNoRecipesDesc": "Recipes you add on the web appear here after syncing.",
  "recipesNoMatches": "No recipes match your search.",
  "recipesSearchHint": "Search by name or ingredient",
  "recipesIngredients": "Ingredients",
  "recipesSteps": "Steps",
  "recipesNoIngredients": "No ingredients added yet.",
  "recipesNoSteps": "No steps added yet.",
  "recipesSeasonality": "Seasonality",
  "recipesType": "Type",
  "recipesOrigin": "Origin",
  "recipesDifficulty": "Difficulty",
  "recipesMealsPerCook": "Meals per cook",
  "recipesAppropriateFor": "Suitable for",
  "recipesNotFound": "This recipe is no longer available.",
  "ratingsTitle": "Ratings",
  "ratingsYourRating": "Your rating",
  "ratingsNoRatings": "No ratings yet.",
  "ratingsCount": "{count, plural, =0{No ratings} =1{1 rating} other{{count} ratings}}",
  "@ratingsCount": { "placeholders": { "count": { "type": "int" } } },
  "enumsMealType": "{value, select, v1{Breakfast} v2{Lunch} v3{Dinner} v4{Snack} other{—}}",
  "@enumsMealType": { "placeholders": { "value": { "type": "String" } } },
  "enumsSeason": "{value, select, v0{All Year} v1{Spring} v2{Summer} v3{Autumn} v4{Winter} other{—}}",
  "@enumsSeason": { "placeholders": { "value": { "type": "String" } } },
  "enumsRecipeType": "{value, select, v1{Main dish} v2{Salad} v3{Appetizer} other{—}}",
  "@enumsRecipeType": { "placeholders": { "value": { "type": "String" } } },
  "enumsRecipeOrigin": "{value, select, v1{Home} v2{Borrowed} v3{Bought} other{—}}",
  "@enumsRecipeOrigin": { "placeholders": { "value": { "type": "String" } } },
  "enumsDifficulty": "{value, select, v1{Easy} v2{Medium} v3{Hard} other{—}}",
  "@enumsDifficulty": { "placeholders": { "value": { "type": "String" } } },
  "errorsRecipeNotFound": "Recipe not found.",
  "errorsAuthRequired": "Please log in to continue.",
  "errorsInvalidCredentials": "Wrong email or password.",
  "errorsEmailExists": "An account with this email already exists.",
  "errorsAuthProviderMismatch": "This email is registered with a password — log in that way instead.",
  "errorsSessionExpired": "Your session has expired. Please log in again.",
  "errorsNotAMember": "You don't have access to this household.",
  "errorsNetwork": "Cannot reach the server. Check your connection.",
  "errorsServerWaking": "The server is starting up. Try again in a minute.",
  "errorsUnknown": "Something went wrong.",
  "settingsTitle": "Settings",
  "settingsLanguage": "Language",
  "settingsLanguageBg": "Български",
  "settingsLanguageEn": "English",
  "settingsPullInterval": "Check for changes every",
  "settingsHours": "{count, plural, =1{1 hour} other{{count} hours}}",
  "@settingsHours": { "placeholders": { "count": { "type": "int" } } },
  "settingsSync": "Sync",
  "settingsSyncNow": "Sync now",
  "syncNever": "Not synced yet",
  "syncRunning": "Syncing…",
  "syncFailed": "Sync failed — will retry later",
  "syncSignInNeeded": "Sign in again to sync",
  "syncSignInAction": "Sign in",
  "syncMinutesAgo": "{count, plural, =0{Synced just now} =1{Synced 1 min ago} other{Synced {count} min ago}}",
  "@syncMinutesAgo": { "placeholders": { "count": { "type": "int" } } },
  "syncHoursAgo": "{count, plural, =1{Synced 1 h ago} other{Synced {count} h ago}}",
  "@syncHoursAgo": { "placeholders": { "count": { "type": "int" } } },
  "syncDaysAgo": "{count, plural, =1{Synced 1 day ago} other{Synced {count} days ago}}",
  "@syncDaysAgo": { "placeholders": { "count": { "type": "int" } } }
}
```

- [ ] **Step 3: Create `app_bg.arb`** (same keys; Bulgarian text; placeholders metadata only needed in the template)

```json
{
  "@@locale": "bg",
  "appTitle": "Рецепти",
  "navRecipes": "Рецепти",
  "navSettings": "Настройки",
  "commonLoading": "Зареждане…",
  "commonError": "Грешка",
  "commonRetry": "Опитай отново",
  "authSignIn": "Вход",
  "authSignUp": "Регистрация",
  "authEmail": "Имейл",
  "authPassword": "Парола",
  "authDisplayName": "Показвано име",
  "authNoAccount": "Нямате акаунт?",
  "authHaveAccount": "Вече имате акаунт?",
  "authWelcomeBack": "Добре дошли отново",
  "authWelcome": "Създайте своя акаунт",
  "authLogout": "Изход",
  "validationRequired": "Полето е задължително.",
  "validationEmail": "Моля, въведете валиден имейл адрес.",
  "validationMinLength": "Минималната дължина е {min} знака.",
  "validationMaxLength": "Максималната дължина е {max} знака.",
  "validationPasswordLetter": "Паролата трябва да съдържа поне една буква.",
  "validationPasswordDigit": "Паролата трябва да съдържа поне една цифра.",
  "recipesTitle": "Рецепти",
  "recipesNoRecipes": "Все още няма рецепти.",
  "recipesNoRecipesDesc": "Рецептите, добавени в уеб приложението, се появяват тук след синхронизация.",
  "recipesNoMatches": "Няма рецепти, отговарящи на търсенето.",
  "recipesSearchHint": "Търсене по име или съставка",
  "recipesIngredients": "Съставки",
  "recipesSteps": "Стъпки",
  "recipesNoIngredients": "Все още няма добавени съставки.",
  "recipesNoSteps": "Все още няма добавени стъпки.",
  "recipesSeasonality": "Сезонност",
  "recipesType": "Вид",
  "recipesOrigin": "Произход",
  "recipesDifficulty": "Трудност",
  "recipesMealsPerCook": "Хранения от едно готвене",
  "recipesAppropriateFor": "Подходяща за",
  "recipesNotFound": "Тази рецепта вече не е налична.",
  "ratingsTitle": "Оценки",
  "ratingsYourRating": "Вашата оценка",
  "ratingsNoRatings": "Няма оценки все още.",
  "ratingsCount": "{count, plural, =0{Няма оценки} =1{1 оценка} other{{count} оценки}}",
  "enumsMealType": "{value, select, v1{Закуска} v2{Обяд} v3{Вечеря} v4{Междинно хранене} other{—}}",
  "enumsSeason": "{value, select, v0{Целогодишно} v1{Пролет} v2{Лято} v3{Есен} v4{Зима} other{—}}",
  "enumsRecipeType": "{value, select, v1{Основно ястие} v2{Салата} v3{Предястие} other{—}}",
  "enumsRecipeOrigin": "{value, select, v1{Домашна} v2{Заимствана} v3{Купена} other{—}}",
  "enumsDifficulty": "{value, select, v1{Лесна} v2{Средна} v3{Трудна} other{—}}",
  "errorsRecipeNotFound": "Рецептата не е намерена.",
  "errorsAuthRequired": "Моля, влезте, за да продължите.",
  "errorsInvalidCredentials": "Грешен имейл или парола.",
  "errorsEmailExists": "Вече съществува акаунт с този имейл.",
  "errorsAuthProviderMismatch": "Този имейл е регистриран с парола — влезте по този начин.",
  "errorsSessionExpired": "Сесията ви изтече. Моля, влезте отново.",
  "errorsNotAMember": "Нямате достъп до това домакинство.",
  "errorsNetwork": "Няма връзка със сървъра. Проверете интернет връзката.",
  "errorsServerWaking": "Сървърът се стартира. Опитайте отново след минута.",
  "errorsUnknown": "Нещо се обърка.",
  "settingsTitle": "Настройки",
  "settingsLanguage": "Език",
  "settingsLanguageBg": "Български",
  "settingsLanguageEn": "English",
  "settingsPullInterval": "Проверявай за промени на всеки",
  "settingsHours": "{count, plural, =1{1 час} other{{count} часа}}",
  "settingsSync": "Синхронизация",
  "settingsSyncNow": "Синхронизирай сега",
  "syncNever": "Все още няма синхронизация",
  "syncRunning": "Синхронизиране…",
  "syncFailed": "Синхронизацията не успя — ще опитаме пак по-късно",
  "syncSignInNeeded": "Влезте отново, за да синхронизирате",
  "syncSignInAction": "Вход",
  "syncMinutesAgo": "{count, plural, =0{Синхронизирано току-що} =1{Синхронизирано преди 1 мин} other{Синхронизирано преди {count} мин}}",
  "syncHoursAgo": "{count, plural, =1{Синхронизирано преди 1 ч} other{Синхронизирано преди {count} ч}}",
  "syncDaysAgo": "{count, plural, =1{Синхронизирано преди 1 ден} other{Синхронизирано преди {count} дни}}"
}
```

- [ ] **Step 4: Generate + test** — `flutter gen-l10n` (creates `lib/core/l10n/app_localizations*.dart`), then `flutter test test/core/l10n/arb_parity_test.dart` → PASS.
- [ ] **Step 5: Commit** — `git add FrontendFlutter && git commit -m "feat(flutter): add bg/en localization"`

### Task 10: API client and error mapping

**Files:** Create `lib/core/api/api_exceptions.dart`, `lib/core/api/api_client.dart`; Test `test/core/api/api_exceptions_test.dart`

- [ ] **Step 1: Failing test**

```dart
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipes_flutter/core/api/api_exceptions.dart';

DioException _withResponse(int status, {Object? data, Map<String, List<String>> headers = const {}}) {
  final options = RequestOptions(path: '/x');
  return DioException(
    requestOptions: options,
    response: Response(requestOptions: options, statusCode: status, data: data, headers: Headers.fromMap(headers)),
  );
}

void main() {
  test('no response maps to NetworkException', () {
    final e = DioException(requestOptions: RequestOptions(path: '/x'), type: DioExceptionType.connectionError);
    expect(mapDioException(e), isA<NetworkException>());
  });

  test('401 keeps the problem code', () {
    final mapped = mapDioException(_withResponse(401, data: {'code': 'InvalidCredentials'}));
    expect(mapped, isA<UnauthorizedException>().having((e) => e.code, 'code', 'InvalidCredentials'));
  });

  test('503 reads Retry-After seconds', () {
    final mapped = mapDioException(_withResponse(503, headers: {'retry-after': ['30']}));
    expect(mapped, isA<ServerUnavailableException>().having((e) => e.retryAfter, 'retryAfter', const Duration(seconds: 30)));
  });

  test('400 validation problem carries field errors', () {
    final mapped = mapDioException(_withResponse(400, data: {
      'title': 'One or more validation errors occurred.',
      'errors': {'Email': ['Invalid email']},
    }));
    expect(mapped, isA<ApiProblemException>()
        .having((e) => e.statusCode, 'status', 400)
        .having((e) => e.validationErrors['Email'], 'errors', ['Invalid email']));
  });

  test('404 with code maps to ApiProblemException', () {
    final mapped = mapDioException(_withResponse(404, data: {'code': 'Recipe.NotFound', 'detail': 'gone'}));
    expect(mapped, isA<ApiProblemException>().having((e) => e.code, 'code', 'Recipe.NotFound'));
  });
}
```

Run: `flutter test test/core/api` → FAIL (missing file).

- [ ] **Step 2: `api_exceptions.dart`**

```dart
import 'package:dio/dio.dart';

/// Everything the API layer throws. Screens turn these into text with `errorMessage`.
sealed class ApiException implements Exception {
  const ApiException();
}

/// No response at all: offline, DNS, timeout.
class NetworkException extends ApiException {
  const NetworkException();
}

/// 401. [code] is the backend problem code (e.g. `InvalidCredentials`) when one was sent.
class UnauthorizedException extends ApiException {
  const UnauthorizedException({this.code});
  final String? code;
}

/// 502/503/504 — typically the free Azure SQL database waking up.
class ServerUnavailableException extends ApiException {
  const ServerUnavailableException({this.retryAfter});
  final Duration? retryAfter;
}

/// Any other non-2xx answer, carrying the ProblemDetails fields the backend sends.
class ApiProblemException extends ApiException {
  const ApiProblemException({
    required this.statusCode,
    this.code,
    this.detail,
    this.validationErrors = const {},
  });

  final int statusCode;
  final String? code;
  final String? detail;
  final Map<String, List<String>> validationErrors;
}

ApiException mapDioException(DioException e) {
  final response = e.response;
  if (response == null) return const NetworkException();

  final status = response.statusCode ?? 0;
  String? code;
  String? detail;
  final validationErrors = <String, List<String>>{};
  final body = response.data;
  if (body is Map) {
    code = body['code'] as String?;
    detail = (body['detail'] ?? body['title']) as String?;
    final errors = body['errors'];
    if (errors is Map) {
      errors.forEach((key, value) {
        if (value is List) validationErrors['$key'] = [for (final v in value) '$v'];
      });
    }
  }

  return switch (status) {
    401 => UnauthorizedException(code: code),
    502 || 503 || 504 => ServerUnavailableException(retryAfter: _retryAfter(response.headers.value('retry-after'))),
    _ => ApiProblemException(statusCode: status, code: code, detail: detail, validationErrors: validationErrors),
  };
}

Duration? _retryAfter(String? value) {
  final seconds = int.tryParse(value?.trim() ?? '');
  return seconds == null ? null : Duration(seconds: seconds);
}
```

- [ ] **Step 3: `api_client.dart`**

```dart
import 'package:dio/dio.dart';

import 'api_exceptions.dart';

/// Emulator → host machine by default; override with --dart-define=API_BASE_URL=...
const apiBaseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: 'http://10.0.2.2:5106');

/// Thin JSON client: bearer token, long timeouts (the free database can take a while to wake), typed errors.
class ApiClient {
  ApiClient({required String baseUrl, required Future<String?> Function() tokenProvider, Dio? dio})
      : _dio = dio ??
            Dio(BaseOptions(
              baseUrl: baseUrl,
              connectTimeout: const Duration(seconds: 30),
              receiveTimeout: const Duration(seconds: 90),
              sendTimeout: const Duration(seconds: 30),
            )) {
    _dio.interceptors.add(InterceptorsWrapper(onRequest: (options, handler) async {
      final token = await tokenProvider();
      if (token != null) options.headers['Authorization'] = 'Bearer $token';
      handler.next(options);
    }));
  }

  final Dio _dio;

  Future<Object?> getJson(String path, {Map<String, Object?>? query}) =>
      _send(() => _dio.get<Object?>(path, queryParameters: query));

  Future<Object?> postJson(String path, Object body) => _send(() => _dio.post<Object?>(path, data: body));

  Future<Object?> _send(Future<Response<Object?>> Function() call) async {
    try {
      return (await call()).data;
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }
}
```

- [ ] **Step 4:** `flutter test test/core/api` → 5 passed. Commit: `git add FrontendFlutter && git commit -m "feat(flutter): add API client with typed errors"`

### Task 11: Session, storage, auth API, session controller

**Files:** Create `lib/core/auth/session.dart`, `session_storage.dart`, `auth_api.dart`, `auth_providers.dart`, `lib/core/api/api_providers.dart`; Test `test/core/auth/session_test.dart`, `test/core/auth/session_controller_test.dart`

- [ ] **Step 1: Failing tests**

`test/core/auth/session_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:recipes_flutter/core/auth/session.dart';

void main() {
  const authResult = {
    'token': 'jwt',
    'expiresAt': '2026-12-13T10:00:00+00:00',
    'user': {'id': 'u1', 'email': 'demo@local', 'displayName': 'Demo', 'provider': 'Local'},
  };

  test('parses the backend AuthResultDto', () {
    final s = Session.fromAuthResult(authResult);
    expect(s.token, 'jwt');
    expect(s.userId, 'u1');
    expect(s.expiresAt, DateTime.utc(2026, 12, 13, 10));
  });

  test('round-trips through JSON', () {
    final s = Session.fromAuthResult(authResult);
    final copy = Session.fromJson(s.toJson());
    expect(copy.userId, s.userId);
    expect(copy.expiresAt, s.expiresAt);
  });

  test('isExpired compares with now', () {
    final s = Session.fromAuthResult(authResult);
    expect(s.isExpired(DateTime.utc(2026, 12, 13, 9)), isFalse);
    expect(s.isExpired(DateTime.utc(2026, 12, 13, 10)), isTrue);
  });
}
```

`test/core/auth/session_controller_test.dart`:

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:recipes_flutter/core/auth/auth_api.dart';
import 'package:recipes_flutter/core/auth/auth_providers.dart';
import 'package:recipes_flutter/core/auth/session.dart';
import 'package:recipes_flutter/core/auth/session_storage.dart';

class _MockAuthApi extends Mock implements AuthApi {}

class _MemoryStorage implements SessionStorage {
  Session? stored;
  @override
  Future<Session?> read() async => stored;
  @override
  Future<void> write(Session session) async => stored = session;
  @override
  Future<void> clear() async => stored = null;
}

final _session = Session(
  token: 't', expiresAt: DateTime.utc(2030), userId: 'u1', email: 'a@b', displayName: 'A');

void main() {
  late _MockAuthApi api;
  late _MemoryStorage storage;
  late ProviderContainer container;

  setUp(() {
    api = _MockAuthApi();
    storage = _MemoryStorage();
    container = ProviderContainer(overrides: [
      authApiProvider.overrideWithValue(api),
      sessionStorageProvider.overrideWithValue(storage),
    ]);
  });
  tearDown(() => container.dispose());

  test('starts with the initial session', () {
    final c = ProviderContainer(overrides: [
      authApiProvider.overrideWithValue(api),
      sessionStorageProvider.overrideWithValue(storage),
      initialSessionProvider.overrideWithValue(_session),
    ]);
    addTearDown(c.dispose);
    expect(c.read(sessionProvider), _session);
  });

  test('login stores and publishes the session', () async {
    when(() => api.login('a@b', 'pw')).thenAnswer((_) async => _session);

    await container.read(sessionProvider.notifier).login('a@b', 'pw');

    expect(container.read(sessionProvider), _session);
    expect(storage.stored, _session);
  });

  test('logout clears storage and state', () async {
    storage.stored = _session;
    await container.read(sessionProvider.notifier).logout();
    expect(container.read(sessionProvider), isNull);
    expect(storage.stored, isNull);
  });
}
```

Run: `flutter test test/core/auth` → FAIL.

- [ ] **Step 2: `session.dart`**

```dart
/// The signed-in user as the app remembers it. `userId` is the JWT `sub`.
class Session {
  const Session({
    required this.token,
    required this.expiresAt,
    required this.userId,
    required this.email,
    required this.displayName,
  });

  /// Parses the backend `AuthResultDto` (`{token, expiresAt, user: {id, email, displayName}}`).
  factory Session.fromAuthResult(Map<String, dynamic> json) {
    final user = json['user'] as Map<String, dynamic>;
    return Session(
      token: json['token'] as String,
      expiresAt: DateTime.parse(json['expiresAt'] as String).toUtc(),
      userId: user['id'] as String,
      email: user['email'] as String,
      displayName: user['displayName'] as String,
    );
  }

  factory Session.fromJson(Map<String, dynamic> json) => Session(
        token: json['token'] as String,
        expiresAt: DateTime.parse(json['expiresAt'] as String).toUtc(),
        userId: json['userId'] as String,
        email: json['email'] as String,
        displayName: json['displayName'] as String,
      );

  final String token;
  final DateTime expiresAt;
  final String userId;
  final String email;
  final String displayName;

  bool isExpired(DateTime now) => !now.isBefore(expiresAt);

  Map<String, dynamic> toJson() => {
        'token': token,
        'expiresAt': expiresAt.toIso8601String(),
        'userId': userId,
        'email': email,
        'displayName': displayName,
      };
}
```

- [ ] **Step 3: `session_storage.dart`**

```dart
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'session.dart';

abstract interface class SessionStorage {
  Future<Session?> read();
  Future<void> write(Session session);
  Future<void> clear();
}

/// Keeps the session (JWT included) in the Android Keystore-backed secure storage.
class SecureSessionStorage implements SessionStorage {
  SecureSessionStorage(this._storage);

  static const _key = 'auth.session';
  final FlutterSecureStorage _storage;

  @override
  Future<Session?> read() async {
    final raw = await _storage.read(key: _key);
    if (raw == null) return null;
    try {
      return Session.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } on Object {
      await clear();
      return null;
    }
  }

  @override
  Future<void> write(Session session) => _storage.write(key: _key, value: jsonEncode(session.toJson()));

  @override
  Future<void> clear() => _storage.delete(key: _key);
}
```

- [ ] **Step 4: `auth_api.dart`**

```dart
import '../api/api_client.dart';
import 'session.dart';

class AuthApi {
  AuthApi(this._client);

  final ApiClient _client;

  Future<Session> login(String email, String password) async => Session.fromAuthResult(
      await _client.postJson('/api/auth/login', {'email': email, 'password': password}) as Map<String, dynamic>);

  Future<Session> register(String email, String password, String displayName) async =>
      Session.fromAuthResult(await _client.postJson(
        '/api/auth/register',
        {'email': email, 'password': password, 'displayName': displayName},
      ) as Map<String, dynamic>);
}
```

- [ ] **Step 5: `api_providers.dart`**

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_providers.dart';
import 'api_client.dart';

final apiClientProvider = Provider<ApiClient>(
  (ref) => ApiClient(baseUrl: apiBaseUrl, tokenProvider: () async => ref.read(sessionProvider)?.token),
);
```

- [ ] **Step 6: `auth_providers.dart`**

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/api_providers.dart';
import 'auth_api.dart';
import 'session.dart';
import 'session_storage.dart';

/// Overridden in main() with the real secure storage.
final sessionStorageProvider = Provider<SessionStorage>((ref) => throw UnimplementedError('override in main'));

/// The session read from storage before the first frame; overridden in main().
final initialSessionProvider = Provider<Session?>((ref) => null);

final authApiProvider = Provider<AuthApi>((ref) => AuthApi(ref.watch(apiClientProvider)));

final sessionProvider = NotifierProvider<SessionController, Session?>(SessionController.new);

class SessionController extends Notifier<Session?> {
  @override
  Session? build() => ref.read(initialSessionProvider);

  Future<void> login(String email, String password) async =>
      _store(await ref.read(authApiProvider).login(email, password));

  Future<void> register(String email, String password, String displayName) async =>
      _store(await ref.read(authApiProvider).register(email, password, displayName));

  /// Clears the token only; the user's local database stays on the device.
  Future<void> logout() async {
    await ref.read(sessionStorageProvider).clear();
    state = null;
  }

  Future<void> _store(Session session) async {
    await ref.read(sessionStorageProvider).write(session);
    state = session;
  }
}
```

- [ ] **Step 7:** `flutter test test/core/auth` → 6 passed. Commit `feat(flutter): add session storage and auth API`.

### Task 12: Recipe DTOs and sync API

**Files:** Create `lib/features/recipes/api/recipe_dto.dart`, `recipes_sync_api.dart`; Test `test/features/recipes/api/recipe_dto_test.dart`

- [ ] **Step 1: Failing test**

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:recipes_flutter/features/recipes/api/recipe_dto.dart';

Map<String, dynamic> recipeJson({String id = 'r1', String name = 'Soup', int version = 1}) => {
      'id': id,
      'name': name,
      'ingredients': [
        {'id': 'i1', 'name': 'Salt', 'quantity': 1.5, 'unit': 'tsp'},
      ],
      'steps': [
        {'id': 's2', 'order': 2, 'instruction': 'Serve'},
        {'id': 's1', 'order': 1, 'instruction': 'Boil'},
      ],
      'averageStars': 4.5,
      'ratingCount': 2,
      'ratings': [
        {'id': 'ra1', 'userId': 'u1', 'stars': 5, 'comment': 'Great', 'createdAt': '2026-12-01T10:00:00+00:00', 'updatedAt': null},
      ],
      'myRating': {'id': 'ra1', 'userId': 'u1', 'stars': 5, 'comment': 'Great', 'createdAt': '2026-12-01T10:00:00+00:00', 'updatedAt': null},
      'imageUrl': 'https://picsum.photos/seed/x/800/600',
      'difficultyLevel': 2,
      'recipeType': 1,
      'origin': 1,
      'mealsPerCook': 2,
      'appropriateForMealTypes': [2, 3],
      'seasonality': 0,
      'updatedAt': '2026-12-05T08:30:00.1234567+00:00',
      'version': version,
    };

void main() {
  test('parses a backend RecipeDto', () {
    final dto = RecipeDto.fromJson(recipeJson());
    expect(dto.name, 'Soup');
    expect(dto.ingredients.single.quantity, 1.5);
    expect(dto.steps.map((s) => s.order), [2, 1]);
    expect(dto.myRatingStars, 5);
    expect(dto.appropriateForMealTypes, [2, 3]);
    expect(dto.updatedAt.isUtc, isTrue);
    expect(dto.version, 1);
  });

  test('parses a sync page', () {
    final page = RecipeSyncPage.fromJson({
      'serverTime': '2026-12-06T12:00:00+00:00',
      'items': [recipeJson()],
      'liveIds': ['r1', 'r2'],
    });
    expect(page.serverTime, DateTime.utc(2026, 12, 6, 12));
    expect(page.items.single.id, 'r1');
    expect(page.liveIds, ['r1', 'r2']);
  });
}
```

- [ ] **Step 2: `recipe_dto.dart`**

```dart
/// Wire shapes of `GET /api/recipes/sync`. Mirrors the backend `RecipeDto`.
class RecipeDto {
  const RecipeDto({
    required this.id,
    required this.name,
    required this.averageStars,
    required this.ratingCount,
    required this.imageUrl,
    required this.difficultyLevel,
    required this.recipeType,
    required this.origin,
    required this.mealsPerCook,
    required this.appropriateForMealTypes,
    required this.seasonality,
    required this.ingredients,
    required this.steps,
    required this.ratings,
    required this.myRatingStars,
    required this.updatedAt,
    required this.version,
  });

  factory RecipeDto.fromJson(Map<String, dynamic> j) => RecipeDto(
        id: j['id'] as String,
        name: j['name'] as String,
        averageStars: (j['averageStars'] as num?)?.toDouble(),
        ratingCount: j['ratingCount'] as int? ?? 0,
        imageUrl: j['imageUrl'] as String?,
        difficultyLevel: j['difficultyLevel'] as int?,
        recipeType: j['recipeType'] as int? ?? 1,
        origin: j['origin'] as int? ?? 1,
        mealsPerCook: j['mealsPerCook'] as int? ?? 1,
        appropriateForMealTypes: [for (final m in j['appropriateForMealTypes'] as List? ?? const []) m as int],
        seasonality: j['seasonality'] as int? ?? 0,
        ingredients: [
          for (final i in j['ingredients'] as List? ?? const []) IngredientDto.fromJson(i as Map<String, dynamic>)
        ],
        steps: [for (final s in j['steps'] as List? ?? const []) StepDto.fromJson(s as Map<String, dynamic>)],
        ratings: [for (final r in j['ratings'] as List? ?? const []) RatingDto.fromJson(r as Map<String, dynamic>)],
        myRatingStars: (j['myRating'] as Map<String, dynamic>?)?['stars'] as int?,
        updatedAt: DateTime.parse(j['updatedAt'] as String).toUtc(),
        version: j['version'] as int? ?? 0,
      );

  final String id;
  final String name;
  final double? averageStars;
  final int ratingCount;
  final String? imageUrl;
  final int? difficultyLevel;
  final int recipeType;
  final int origin;
  final int mealsPerCook;
  final List<int> appropriateForMealTypes;
  final int seasonality;
  final List<IngredientDto> ingredients;
  final List<StepDto> steps;
  final List<RatingDto> ratings;
  final int? myRatingStars;
  final DateTime updatedAt;
  final int version;
}

class IngredientDto {
  const IngredientDto({required this.id, required this.name, required this.quantity, required this.unit});

  factory IngredientDto.fromJson(Map<String, dynamic> j) => IngredientDto(
        id: j['id'] as String,
        name: j['name'] as String,
        quantity: (j['quantity'] as num).toDouble(),
        unit: j['unit'] as String? ?? '',
      );

  final String id;
  final String name;
  final double quantity;
  final String unit;
}

class StepDto {
  const StepDto({required this.id, required this.order, required this.instruction});

  factory StepDto.fromJson(Map<String, dynamic> j) =>
      StepDto(id: j['id'] as String, order: j['order'] as int, instruction: j['instruction'] as String);

  final String id;
  final int order;
  final String instruction;
}

class RatingDto {
  const RatingDto({
    required this.id,
    required this.userId,
    required this.stars,
    required this.comment,
    required this.createdAt,
  });

  factory RatingDto.fromJson(Map<String, dynamic> j) => RatingDto(
        id: j['id'] as String,
        userId: j['userId'] as String,
        stars: j['stars'] as int,
        comment: j['comment'] as String?,
        createdAt: DateTime.parse(j['createdAt'] as String).toUtc(),
      );

  final String id;
  final String userId;
  final int stars;
  final String? comment;
  final DateTime createdAt;
}

class RecipeSyncPage {
  const RecipeSyncPage({required this.serverTime, required this.items, required this.liveIds});

  factory RecipeSyncPage.fromJson(Map<String, dynamic> j) => RecipeSyncPage(
        serverTime: DateTime.parse(j['serverTime'] as String).toUtc(),
        items: [for (final i in j['items'] as List) RecipeDto.fromJson(i as Map<String, dynamic>)],
        liveIds: [for (final id in j['liveIds'] as List) id as String],
      );

  final DateTime serverTime;
  final List<RecipeDto> items;
  final List<String> liveIds;
}
```

- [ ] **Step 3: `recipes_sync_api.dart`**

```dart
import '../../../core/api/api_client.dart';
import 'recipe_dto.dart';

class RecipesSyncApi {
  RecipesSyncApi(this._client);

  final ApiClient _client;

  Future<RecipeSyncPage> fetch({DateTime? changedSince, List<String> ids = const []}) async {
    final json = await _client.getJson('/api/recipes/sync', query: {
      if (changedSince != null) 'changedSince': changedSince.toUtc().toIso8601String(),
      if (ids.isNotEmpty) 'ids': ids,
    });
    return RecipeSyncPage.fromJson(json as Map<String, dynamic>);
  }
}
```

- [ ] **Step 4:** `flutter test test/features/recipes/api` → 2 passed. Commit `feat(flutter): add recipe sync DTOs and API`.

### Task 13: drift database + recipes repository + search

**Files:** Create `lib/features/recipes/data/recipe_tables.dart`, `lib/core/db/sync_state_table.dart`, `lib/core/db/app_database.dart`, `lib/features/recipes/data/recipes_repository.dart`, `lib/features/recipes/logic/recipe_search.dart`; Test `test/features/recipes/data/recipes_repository_test.dart`, `test/features/recipes/logic/recipe_search_test.dart`, shared fixture `test/support/recipe_fixtures.dart`

- [ ] **Step 1: Tables**

`recipe_tables.dart`:

```dart
import 'package:drift/drift.dart';

@DataClassName('RecipeRow')
class Recipes extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  RealColumn get averageStars => real().nullable()();
  IntColumn get ratingCount => integer()();
  TextColumn get imageUrl => text().nullable()();
  IntColumn get difficultyLevel => integer().nullable()();
  IntColumn get recipeType => integer()();
  IntColumn get origin => integer()();
  IntColumn get mealsPerCook => integer()();

  /// Comma-separated MealType ints, e.g. "2,3".
  TextColumn get appropriateForMealTypes => text()();
  IntColumn get seasonality => integer()();
  IntColumn get myRatingStars => integer().nullable()();
  DateTimeColumn get updatedAt => dateTime()();
  IntColumn get version => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('IngredientRow')
class RecipeIngredients extends Table {
  TextColumn get id => text()();
  TextColumn get recipeId => text()();
  TextColumn get name => text()();
  RealColumn get quantity => real()();
  TextColumn get unit => text()();
  IntColumn get position => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('StepRow')
class RecipeSteps extends Table {
  TextColumn get id => text()();
  TextColumn get recipeId => text()();
  IntColumn get stepOrder => integer()();
  TextColumn get instruction => text()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('RatingRow')
class RecipeRatings extends Table {
  TextColumn get id => text()();
  TextColumn get recipeId => text()();
  TextColumn get userId => text()();
  IntColumn get stars => integer()();
  TextColumn get comment => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}
```

`sync_state_table.dart`:

```dart
import 'package:drift/drift.dart';

/// Key/value store for sync bookkeeping (watermarks and run metadata), kept in the user's database.
@DataClassName('SyncStateRow')
class SyncStates extends Table {
  TextColumn get key => text()();
  TextColumn get value => text().nullable()();

  @override
  Set<Column> get primaryKey => {key};
}
```

`app_database.dart`:

```dart
import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../../features/recipes/data/recipe_tables.dart';
import 'sync_state_table.dart';

part 'app_database.g.dart';

/// One database file per signed-in user (`recipes_<userId>`), so accounts never mix.
@DriftDatabase(tables: [Recipes, RecipeIngredients, RecipeSteps, RecipeRatings, SyncStates])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  factory AppDatabase.forUser(String userId) => AppDatabase(driftDatabase(name: 'recipes_$userId'));

  @override
  int get schemaVersion => 1;
}
```

Run: `dart run build_runner build --delete-conflicting-outputs` → generates `app_database.g.dart`.

- [ ] **Step 2: Test fixtures** `test/support/recipe_fixtures.dart`

```dart
import 'package:recipes_flutter/features/recipes/api/recipe_dto.dart';

RecipeDto recipeDto({
  String id = 'r1',
  String name = 'Soup',
  List<String> ingredients = const ['Salt'],
  List<String> steps = const ['Boil'],
  int version = 1,
}) =>
    RecipeDto(
      id: id,
      name: name,
      averageStars: 4.5,
      ratingCount: 1,
      imageUrl: null,
      difficultyLevel: 1,
      recipeType: 1,
      origin: 1,
      mealsPerCook: 1,
      appropriateForMealTypes: const [3],
      seasonality: 0,
      ingredients: [
        for (var i = 0; i < ingredients.length; i++)
          IngredientDto(id: '$id-i$i', name: ingredients[i], quantity: 1, unit: 'pcs'),
      ],
      steps: [for (var i = 0; i < steps.length; i++) StepDto(id: '$id-s$i', order: i + 1, instruction: steps[i])],
      ratings: [
        RatingDto(id: '$id-r', userId: 'u1', stars: 5, comment: null, createdAt: DateTime.utc(2026, 12, 1)),
      ],
      myRatingStars: 5,
      updatedAt: DateTime.utc(2026, 12, 5),
      version: version,
    );
```

- [ ] **Step 3: Failing repository + search tests**

`test/features/recipes/data/recipes_repository_test.dart`:

```dart
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipes_flutter/core/db/app_database.dart';
import 'package:recipes_flutter/features/recipes/data/recipes_repository.dart';

import '../../../support/recipe_fixtures.dart';

void main() {
  late AppDatabase db;
  late RecipesRepository repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = RecipesRepository(db);
  });
  tearDown(() => db.close());

  test('applyPull inserts recipes with children, sorted by name', () async {
    await repo.applyPull(upserts: [recipeDto(id: 'b', name: 'Борш'), recipeDto(id: 'a', name: 'apple pie')], removeIds: {});

    final list = await repo.watchAll().first;
    expect(list.map((i) => i.recipe.name), ['apple pie', 'Борш']);
    expect(list.first.ingredientNames, ['Salt']);
  });

  test('applyPull replaces children of an existing recipe', () async {
    await repo.applyPull(upserts: [recipeDto(ingredients: ['Salt', 'Pepper'])], removeIds: {});
    await repo.applyPull(upserts: [recipeDto(ingredients: ['Sugar'], version: 2)], removeIds: {});

    final detail = await repo.watchDetail('r1').first;
    expect(detail!.ingredients.map((i) => i.name), ['Sugar']);
    expect(detail.recipe.version, 2);
  });

  test('applyPull removes recipes and their children', () async {
    await repo.applyPull(upserts: [recipeDto(id: 'r1'), recipeDto(id: 'r2')], removeIds: {});
    await repo.applyPull(upserts: [], removeIds: {'r1'});

    expect(await repo.allIds(), {'r2'});
    expect(await repo.watchDetail('r1').first, isNull);
    expect(await db.select(db.recipeIngredients).get(), hasLength(1));
  });

  test('watchDetail orders steps by order', () async {
    await repo.applyPull(upserts: [recipeDto(steps: ['First', 'Second'])], removeIds: {});

    final detail = await repo.watchDetail('r1').first;
    expect(detail!.steps.map((s) => s.instruction), ['First', 'Second']);
    expect(detail.ratings, hasLength(1));
  });
}
```

`test/features/recipes/logic/recipe_search_test.dart`:

```dart
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipes_flutter/core/db/app_database.dart';
import 'package:recipes_flutter/features/recipes/data/recipes_repository.dart';
import 'package:recipes_flutter/features/recipes/logic/recipe_search.dart';

import '../../../support/recipe_fixtures.dart';

void main() {
  late List<RecipeListItem> items;

  setUpAll(() async {
    final db = AppDatabase(NativeDatabase.memory());
    final repo = RecipesRepository(db);
    await repo.applyPull(upserts: [
      recipeDto(id: '1', name: 'Пилешка супа', ingredients: ['Пиле', 'Моркови']),
      recipeDto(id: '2', name: 'Tomato salad', ingredients: ['Tomato', 'Feta']),
    ], removeIds: {});
    items = await repo.watchAll().first;
    await db.close();
  });

  test('empty query returns everything', () => expect(filterRecipes(items, '  '), hasLength(2)));

  test('matches name case-insensitively, including Cyrillic', () {
    expect(filterRecipes(items, 'ПИЛЕШКА').map((i) => i.recipe.id), ['1']);
  });

  test('matches ingredient names', () {
    expect(filterRecipes(items, 'feta').map((i) => i.recipe.id), ['2']);
    expect(filterRecipes(items, 'морк').map((i) => i.recipe.id), ['1']);
  });
}
```

Run: `flutter test test/features/recipes` → FAIL.

- [ ] **Step 4: `recipes_repository.dart`**

```dart
import 'package:drift/drift.dart';

import '../../../core/db/app_database.dart';
import '../api/recipe_dto.dart';

class RecipeListItem {
  const RecipeListItem({required this.recipe, required this.ingredientNames});

  final RecipeRow recipe;
  final List<String> ingredientNames;
}

class RecipeDetail {
  const RecipeDetail({required this.recipe, required this.ingredients, required this.steps, required this.ratings});

  final RecipeRow recipe;
  final List<IngredientRow> ingredients;
  final List<StepRow> steps;
  final List<RatingRow> ratings;
}

/// Local recipe store. Screens read only from here; the sync engine writes through [applyPull].
class RecipesRepository {
  RecipesRepository(this._db);

  final AppDatabase _db;

  /// All recipes, name-sorted in Dart (SQLite NOCASE only folds ASCII; names are often Cyrillic).
  Stream<List<RecipeListItem>> watchAll() => _db.select(_db.recipes).watch().asyncMap((rows) async {
        final ingredients = await (_db.select(_db.recipeIngredients)
              ..orderBy([(i) => OrderingTerm(expression: i.position)]))
            .get();
        final byRecipe = <String, List<String>>{};
        for (final i in ingredients) {
          byRecipe.putIfAbsent(i.recipeId, () => []).add(i.name);
        }
        final items = [
          for (final r in rows) RecipeListItem(recipe: r, ingredientNames: byRecipe[r.id] ?? const []),
        ];
        items.sort((a, b) => a.recipe.name.toLowerCase().compareTo(b.recipe.name.toLowerCase()));
        return items;
      });

  Stream<RecipeDetail?> watchDetail(String id) =>
      (_db.select(_db.recipes)..where((r) => r.id.equals(id))).watchSingleOrNull().asyncMap((row) async {
        if (row == null) return null;
        final ingredients = await (_db.select(_db.recipeIngredients)
              ..where((i) => i.recipeId.equals(id))
              ..orderBy([(i) => OrderingTerm(expression: i.position)]))
            .get();
        final steps = await (_db.select(_db.recipeSteps)
              ..where((s) => s.recipeId.equals(id))
              ..orderBy([(s) => OrderingTerm(expression: s.stepOrder)]))
            .get();
        final ratings = await (_db.select(_db.recipeRatings)
              ..where((r) => r.recipeId.equals(id))
              ..orderBy([(r) => OrderingTerm(expression: r.createdAt, mode: OrderingMode.desc)]))
            .get();
        return RecipeDetail(recipe: row, ingredients: ingredients, steps: steps, ratings: ratings);
      });

  Future<Set<String>> allIds() async {
    final query = _db.selectOnly(_db.recipes)..addColumns([_db.recipes.id]);
    return {for (final row in await query.get()) row.read(_db.recipes.id)!};
  }

  /// Upserts pulled recipes (replacing their children) and deletes [removeIds], in one transaction.
  Future<void> applyPull({required List<RecipeDto> upserts, required Set<String> removeIds}) =>
      _db.transaction(() async {
        final touched = {...removeIds, for (final r in upserts) r.id}.toList();
        if (touched.isNotEmpty) {
          await (_db.delete(_db.recipeIngredients)..where((t) => t.recipeId.isIn(touched))).go();
          await (_db.delete(_db.recipeSteps)..where((t) => t.recipeId.isIn(touched))).go();
          await (_db.delete(_db.recipeRatings)..where((t) => t.recipeId.isIn(touched))).go();
        }
        if (removeIds.isNotEmpty) {
          await (_db.delete(_db.recipes)..where((t) => t.id.isIn(removeIds.toList()))).go();
        }
        await _db.batch((b) {
          for (final r in upserts) {
            b.insert(_db.recipes, _recipeRow(r), mode: InsertMode.insertOrReplace);
            b.insertAll(_db.recipeIngredients, [
              for (var i = 0; i < r.ingredients.length; i++)
                RecipeIngredientsCompanion.insert(
                  id: r.ingredients[i].id,
                  recipeId: r.id,
                  name: r.ingredients[i].name,
                  quantity: r.ingredients[i].quantity,
                  unit: r.ingredients[i].unit,
                  position: i,
                ),
            ]);
            b.insertAll(_db.recipeSteps, [
              for (final s in r.steps)
                RecipeStepsCompanion.insert(id: s.id, recipeId: r.id, stepOrder: s.order, instruction: s.instruction),
            ]);
            b.insertAll(_db.recipeRatings, [
              for (final x in r.ratings)
                RecipeRatingsCompanion.insert(
                  id: x.id,
                  recipeId: r.id,
                  userId: x.userId,
                  stars: x.stars,
                  comment: Value(x.comment),
                  createdAt: x.createdAt,
                ),
            ]);
          }
        });
      });

  RecipesCompanion _recipeRow(RecipeDto r) => RecipesCompanion.insert(
        id: r.id,
        name: r.name,
        averageStars: Value(r.averageStars),
        ratingCount: r.ratingCount,
        imageUrl: Value(r.imageUrl),
        difficultyLevel: Value(r.difficultyLevel),
        recipeType: r.recipeType,
        origin: r.origin,
        mealsPerCook: r.mealsPerCook,
        appropriateForMealTypes: r.appropriateForMealTypes.join(','),
        seasonality: r.seasonality,
        myRatingStars: Value(r.myRatingStars),
        updatedAt: r.updatedAt,
        version: r.version,
      );
}
```

- [ ] **Step 5: `recipe_search.dart`**

```dart
import '../data/recipes_repository.dart';

/// Case-insensitive (Unicode-aware) match on recipe name or any ingredient name.
List<RecipeListItem> filterRecipes(List<RecipeListItem> items, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return items;
  return items
      .where((i) =>
          i.recipe.name.toLowerCase().contains(q) || i.ingredientNames.any((n) => n.toLowerCase().contains(q)))
      .toList();
}
```

- [ ] **Step 6:** `flutter test test/features/recipes` → all passed. Commit `feat(flutter): add drift database and recipes repository`.

### Task 14: Sync engine (pure Dart)

**Files:** Create `lib/core/sync/sync_ports.dart`, `sync_schedule.dart`, `sync_engine.dart`; Test `test/core/sync/sync_schedule_test.dart`, `test/core/sync/sync_engine_test.dart`

- [ ] **Step 1: Failing tests**

`test/core/sync/sync_schedule_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:recipes_flutter/core/sync/sync_ports.dart';
import 'package:recipes_flutter/core/sync/sync_schedule.dart';

void main() {
  final now = DateTime.utc(2026, 12, 6, 12);
  const schedule = SyncSchedule(interval: Duration(hours: 6));

  test('never synced is due', () => expect(schedule.isDue(const SyncMeta(), now, manual: false), isTrue));

  test('inside the interval is not due', () {
    final meta = SyncMeta(lastSuccessAt: now.subtract(const Duration(hours: 2)));
    expect(schedule.isDue(meta, now, manual: false), isFalse);
  });

  test('after the interval is due', () {
    final meta = SyncMeta(lastSuccessAt: now.subtract(const Duration(hours: 6)));
    expect(schedule.isDue(meta, now, manual: false), isTrue);
  });

  test('manual always runs, even during back-off', () {
    final meta = SyncMeta(failureCount: 2, nextAttemptAt: now.add(const Duration(hours: 1)));
    expect(schedule.isDue(meta, now, manual: true), isTrue);
  });

  test('back-off blocks automatic runs until it elapses, then retries', () {
    final meta = SyncMeta(
      lastSuccessAt: now.subtract(const Duration(minutes: 30)),
      failureCount: 1,
      nextAttemptAt: now.add(const Duration(minutes: 5)),
    );
    expect(schedule.isDue(meta, now, manual: false), isFalse);
    expect(schedule.isDue(meta, now.add(const Duration(minutes: 6)), manual: false), isTrue);
  });

  test('back-off grows 15 min, 1 h, then the interval', () {
    expect(schedule.backoffFor(1), const Duration(minutes: 15));
    expect(schedule.backoffFor(2), const Duration(hours: 1));
    expect(schedule.backoffFor(3), const Duration(hours: 6));
  });
}
```

`test/core/sync/sync_engine_test.dart`:

```dart
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:recipes_flutter/core/api/api_exceptions.dart';
import 'package:recipes_flutter/core/sync/sync_engine.dart';
import 'package:recipes_flutter/core/sync/sync_ports.dart';
import 'package:recipes_flutter/core/sync/sync_schedule.dart';

class FakeResource implements SyncResource {
  FakeResource({this.local = const {}});

  Set<String> local;
  final List<DateTime?> sinceCalls = [];
  final List<List<String>> idCalls = [];
  PullBatch Function(DateTime? since)? onChanges;
  Object? error;
  Completer<void>? gate;
  List<PullBatch>? committedBatches;
  Set<String>? committedRemovals;

  @override
  String get kind => 'recipes';

  @override
  Future<PullBatch> fetchChanges(DateTime? changedSince) async {
    sinceCalls.add(changedSince);
    if (gate != null) await gate!.future;
    if (error != null) throw error!;
    return onChanges!(changedSince);
  }

  @override
  Future<PullBatch> fetchByIds(List<String> ids) async {
    idCalls.add(ids);
    return PullBatch(serverTime: DateTime.utc(2000), itemIds: ids, liveIds: const [], payload: ids);
  }

  @override
  Future<Set<String>> localIds() async => local;

  @override
  Future<void> commit({required List<PullBatch> batches, required Set<String> removeIds}) async {
    committedBatches = batches;
    committedRemovals = removeIds;
  }
}

class MemoryStateStore implements SyncStateStore {
  SyncMeta meta = const SyncMeta();
  final Map<String, DateTime> watermarks = {};

  @override
  Future<SyncMeta> readMeta() async => meta;
  @override
  Future<void> writeMeta(SyncMeta value) async => meta = value;
  @override
  Future<DateTime?> readWatermark(String kind) async => watermarks[kind];
  @override
  Future<void> writeWatermark(String kind, DateTime value) async => watermarks[kind] = value;
}

void main() {
  final now = DateTime.utc(2026, 12, 6, 12);
  final serverTime = DateTime.utc(2026, 12, 6, 11, 59);
  late FakeResource resource;
  late MemoryStateStore state;
  late SyncEngine engine;

  PullBatch batch({List<String> items = const [], List<String> live = const []}) =>
      PullBatch(serverTime: serverTime, itemIds: items, liveIds: live, payload: items);

  setUp(() {
    resource = FakeResource();
    state = MemoryStateStore();
    engine = SyncEngine(
      resources: [resource],
      state: state,
      schedule: const SyncSchedule(interval: Duration(hours: 6)),
      clock: () => now,
    );
  });

  test('first sync pulls everything and stores the server watermark', () async {
    resource.onChanges = (_) => batch(items: ['a', 'b'], live: ['a', 'b']);

    final result = await engine.run();

    expect(result.status, SyncRunStatus.synced);
    expect(resource.sinceCalls, [null]);
    expect(state.watermarks['recipes'], serverTime);
    expect(state.meta.lastSuccessAt, now);
    expect(state.meta.lastOutcome, SyncOutcome.synced);
  });

  test('incremental sync sends the watermark', () async {
    state.watermarks['recipes'] = DateTime.utc(2026, 12, 1);
    resource.onChanges = (_) => batch(live: const []);

    await engine.run(manual: true);

    expect(resource.sinceCalls, [DateTime.utc(2026, 12, 1)]);
  });

  test('local recipes missing from liveIds are removed', () async {
    resource.local = {'a', 'gone'};
    resource.onChanges = (_) => batch(live: ['a']);

    await engine.run();

    expect(resource.committedRemovals, {'gone'});
  });

  test('live ids unknown locally are fetched by id in chunks of 200', () async {
    resource.local = {};
    final live = [for (var i = 0; i < 250; i++) 'id$i'];
    resource.onChanges = (_) => batch(items: ['id0'], live: live);

    await engine.run();

    expect(resource.idCalls, hasLength(2));
    expect(resource.idCalls[0], hasLength(200));
    expect(resource.idCalls[1], hasLength(49));
    expect(resource.idCalls.expand((c) => c), isNot(contains('id0')));
    expect(resource.committedBatches, hasLength(3));
  });

  test('not due inside the interval makes no request', () async {
    state.meta = SyncMeta(lastSuccessAt: now.subtract(const Duration(hours: 1)));

    final result = await engine.run();

    expect(result.status, SyncRunStatus.notDue);
    expect(resource.sinceCalls, isEmpty);
  });

  test('401 reports sign-in needed and keeps watermark and data', () async {
    state.watermarks['recipes'] = DateTime.utc(2026, 12, 1);
    resource.error = const UnauthorizedException();

    final result = await engine.run();

    expect(result.status, SyncRunStatus.signInNeeded);
    expect(state.watermarks['recipes'], DateTime.utc(2026, 12, 1));
    expect(resource.committedBatches, isNull);
    expect(state.meta.lastOutcome, SyncOutcome.signInNeeded);
  });

  test('network failure backs off 15 minutes without moving the watermark', () async {
    resource.error = const NetworkException();

    final result = await engine.run();

    expect(result.status, SyncRunStatus.failed);
    expect(state.meta.failureCount, 1);
    expect(state.meta.nextAttemptAt, now.add(const Duration(minutes: 15)));
    expect(state.watermarks, isEmpty);
  });

  test('503 with Retry-After waits that long and does not count as a failure', () async {
    resource.error = const ServerUnavailableException(retryAfter: Duration(seconds: 40));

    await engine.run();

    expect(state.meta.failureCount, 0);
    expect(state.meta.nextAttemptAt, now.add(const Duration(seconds: 40)));
  });

  test('unexpected payload errors are reported as a failed run, not thrown', () async {
    resource.error = TypeError();

    final result = await engine.run();

    expect(result.status, SyncRunStatus.failed);
  });

  test('success clears failure state', () async {
    state.meta = SyncMeta(failureCount: 2, nextAttemptAt: now.subtract(const Duration(minutes: 1)));
    resource.onChanges = (_) => batch();

    await engine.run();

    expect(state.meta.failureCount, 0);
    expect(state.meta.nextAttemptAt, isNull);
  });

  test('a second run while one is going returns busy', () async {
    resource.gate = Completer<void>();
    resource.onChanges = (_) => batch();

    final first = engine.run(manual: true);
    final second = await engine.run(manual: true);
    resource.gate!.complete();

    expect(second.status, SyncRunStatus.busy);
    expect((await first).status, SyncRunStatus.synced);
  });
}
```

Run: `flutter test test/core/sync` → FAIL.

- [ ] **Step 2: `sync_ports.dart`**

```dart
/// One pulled page as the engine sees it. [payload] is opaque: only the owning [SyncResource] reads it.
class PullBatch {
  const PullBatch({required this.serverTime, required this.itemIds, required this.liveIds, required this.payload});

  final DateTime serverTime;
  final List<String> itemIds;
  final List<String> liveIds;
  final Object payload;
}

/// One record kind (recipes now; shopping lists, meal plans… in later phases): how to fetch it from the
/// server and how to apply it to the local database.
abstract interface class SyncResource {
  String get kind;
  Future<PullBatch> fetchChanges(DateTime? changedSince);
  Future<PullBatch> fetchByIds(List<String> ids);
  Future<Set<String>> localIds();

  /// Applies every batch and removes [removeIds] atomically.
  Future<void> commit({required List<PullBatch> batches, required Set<String> removeIds});
}

enum SyncOutcome { synced, failed, signInNeeded }

/// Run bookkeeping. All times UTC.
class SyncMeta {
  const SyncMeta({
    this.lastAttemptAt,
    this.lastSuccessAt,
    this.lastServerContactAt,
    this.nextAttemptAt,
    this.failureCount = 0,
    this.lastOutcome,
  });

  factory SyncMeta.fromJson(Map<String, dynamic> j) => SyncMeta(
        lastAttemptAt: _date(j['lastAttemptAt']),
        lastSuccessAt: _date(j['lastSuccessAt']),
        lastServerContactAt: _date(j['lastServerContactAt']),
        nextAttemptAt: _date(j['nextAttemptAt']),
        failureCount: j['failureCount'] as int? ?? 0,
        lastOutcome: SyncOutcome.values.asNameMap()[j['lastOutcome']],
      );

  final DateTime? lastAttemptAt;
  final DateTime? lastSuccessAt;

  /// Last time the server answered at all. FL-2 pushes only "ride" a wake when this is recent.
  final DateTime? lastServerContactAt;

  /// Automatic runs wait until this time (back-off or Retry-After).
  final DateTime? nextAttemptAt;
  final int failureCount;
  final SyncOutcome? lastOutcome;

  Map<String, dynamic> toJson() => {
        'lastAttemptAt': lastAttemptAt?.toIso8601String(),
        'lastSuccessAt': lastSuccessAt?.toIso8601String(),
        'lastServerContactAt': lastServerContactAt?.toIso8601String(),
        'nextAttemptAt': nextAttemptAt?.toIso8601String(),
        'failureCount': failureCount,
        'lastOutcome': lastOutcome?.name,
      };

  static DateTime? _date(Object? v) => v == null ? null : DateTime.parse(v as String).toUtc();
}

abstract interface class SyncStateStore {
  Future<SyncMeta> readMeta();
  Future<void> writeMeta(SyncMeta meta);
  Future<DateTime?> readWatermark(String kind);
  Future<void> writeWatermark(String kind, DateTime value);
}
```

- [ ] **Step 3: `sync_schedule.dart`**

```dart
import 'sync_ports.dart';

/// "Ride an existing wake": automatic runs only when the pull interval has passed (or a back-off elapsed);
/// the user's own refresh always runs.
class SyncSchedule {
  const SyncSchedule({required this.interval});

  static const firstBackoff = Duration(minutes: 15);
  static const secondBackoff = Duration(hours: 1);

  final Duration interval;

  bool isDue(SyncMeta meta, DateTime now, {required bool manual}) {
    if (manual) return true;
    final next = meta.nextAttemptAt;
    if (next != null) return !now.isBefore(next);
    final last = meta.lastSuccessAt;
    return last == null || now.difference(last) >= interval;
  }

  Duration backoffFor(int failureCount) => switch (failureCount) {
        <= 1 => firstBackoff,
        2 => secondBackoff,
        _ => interval,
      };
}
```

- [ ] **Step 4: `sync_engine.dart`**

```dart
import 'dart:math';

import '../api/api_exceptions.dart';
import 'sync_ports.dart';
import 'sync_schedule.dart';

enum SyncRunStatus { synced, notDue, busy, failed, signInNeeded }

class SyncRunResult {
  const SyncRunResult(this.status, {this.changed = 0});

  final SyncRunStatus status;

  /// Records upserted or removed locally in this run.
  final int changed;
}

/// Pull-only sync (FL-1). Pure Dart over ports so it is tested without Flutter.
/// The watermark is the server's `serverTime`, written only after the resource committed the pull.
class SyncEngine {
  SyncEngine({
    required this.resources,
    required this.state,
    required this.schedule,
    DateTime Function()? clock,
  }) : _clock = clock ?? (() => DateTime.now().toUtc());

  static const maxIdsPerRequest = 200;

  final List<SyncResource> resources;
  final SyncStateStore state;
  final SyncSchedule schedule;
  final DateTime Function() _clock;
  bool _running = false;

  Future<SyncRunResult> run({bool manual = false}) async {
    if (_running) return const SyncRunResult(SyncRunStatus.busy);
    _running = true;
    try {
      final meta = await state.readMeta();
      final startedAt = _clock();
      if (!schedule.isDue(meta, startedAt, manual: manual)) {
        return const SyncRunResult(SyncRunStatus.notDue);
      }
      return await _runDue(meta, startedAt);
    } finally {
      _running = false;
    }
  }

  Future<SyncRunResult> _runDue(SyncMeta meta, DateTime startedAt) async {
    try {
      var changed = 0;
      for (final resource in resources) {
        changed += await _pull(resource);
      }
      final finishedAt = _clock();
      await state.writeMeta(SyncMeta(
        lastAttemptAt: startedAt,
        lastSuccessAt: finishedAt,
        lastServerContactAt: finishedAt,
        lastOutcome: SyncOutcome.synced,
      ));
      return SyncRunResult(SyncRunStatus.synced, changed: changed);
    } on UnauthorizedException {
      await state.writeMeta(SyncMeta(
        lastAttemptAt: startedAt,
        lastSuccessAt: meta.lastSuccessAt,
        lastServerContactAt: _clock(),
        failureCount: meta.failureCount,
        lastOutcome: SyncOutcome.signInNeeded,
      ));
      return const SyncRunResult(SyncRunStatus.signInNeeded);
    } on ServerUnavailableException catch (e) {
      // The free database is waking: wait as told, quietly. Without Retry-After it is a normal failure.
      final failures = e.retryAfter == null ? meta.failureCount + 1 : meta.failureCount;
      await _recordFailure(meta, startedAt, failures, e.retryAfter ?? schedule.backoffFor(failures));
      return const SyncRunResult(SyncRunStatus.failed);
    } catch (_) {
      final failures = meta.failureCount + 1;
      await _recordFailure(meta, startedAt, failures, schedule.backoffFor(failures));
      return const SyncRunResult(SyncRunStatus.failed);
    }
  }

  Future<void> _recordFailure(SyncMeta meta, DateTime startedAt, int failures, Duration wait) =>
      state.writeMeta(SyncMeta(
        lastAttemptAt: startedAt,
        lastSuccessAt: meta.lastSuccessAt,
        lastServerContactAt: meta.lastServerContactAt,
        nextAttemptAt: startedAt.add(wait),
        failureCount: failures,
        lastOutcome: SyncOutcome.failed,
      ));

  Future<int> _pull(SyncResource resource) async {
    final watermark = await state.readWatermark(resource.kind);
    final first = await resource.fetchChanges(watermark);
    final local = await resource.localIds();
    final live = first.liveIds.toSet();

    final missing = live.difference(local).difference(first.itemIds.toSet()).toList();
    final batches = [first];
    for (var i = 0; i < missing.length; i += maxIdsPerRequest) {
      batches.add(await resource.fetchByIds(missing.sublist(i, min(i + maxIdsPerRequest, missing.length))));
    }

    final remove = local.difference(live);
    await resource.commit(batches: batches, removeIds: remove);
    await state.writeWatermark(resource.kind, first.serverTime);
    return batches.fold<int>(0, (n, b) => n + b.itemIds.length) + remove.length;
  }
}
```

- [ ] **Step 5:** `flutter test test/core/sync` → all passed. Commit `feat(flutter): add pure-Dart pull sync engine`.

### Task 15: Drift state store + recipes sync resource

**Files:** Create `lib/core/sync/drift_sync_state_store.dart`, `lib/features/recipes/data/recipes_sync_resource.dart`; Test `test/core/sync/drift_sync_state_store_test.dart`, `test/features/recipes/data/recipes_sync_resource_test.dart`

- [ ] **Step 1: Failing tests**

`test/core/sync/drift_sync_state_store_test.dart`:

```dart
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipes_flutter/core/db/app_database.dart';
import 'package:recipes_flutter/core/sync/drift_sync_state_store.dart';
import 'package:recipes_flutter/core/sync/sync_ports.dart';

void main() {
  late AppDatabase db;
  late DriftSyncStateStore store;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    store = DriftSyncStateStore(db);
  });
  tearDown(() => db.close());

  test('empty store returns defaults', () async {
    expect((await store.readMeta()).failureCount, 0);
    expect(await store.readWatermark('recipes'), isNull);
  });

  test('meta and watermark round-trip with microsecond precision', () async {
    final mark = DateTime.utc(2026, 12, 6, 11, 59, 1, 123, 456);
    await store.writeWatermark('recipes', mark);
    await store.writeMeta(SyncMeta(lastSuccessAt: mark, failureCount: 2, lastOutcome: SyncOutcome.failed));

    expect(await store.readWatermark('recipes'), mark);
    final meta = await store.readMeta();
    expect(meta.lastSuccessAt, mark);
    expect(meta.failureCount, 2);
    expect(meta.lastOutcome, SyncOutcome.failed);
  });
}
```

`test/features/recipes/data/recipes_sync_resource_test.dart`:

```dart
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:recipes_flutter/core/db/app_database.dart';
import 'package:recipes_flutter/features/recipes/api/recipe_dto.dart';
import 'package:recipes_flutter/features/recipes/api/recipes_sync_api.dart';
import 'package:recipes_flutter/features/recipes/data/recipes_repository.dart';
import 'package:recipes_flutter/features/recipes/data/recipes_sync_resource.dart';

import '../../../support/recipe_fixtures.dart';

class _MockApi extends Mock implements RecipesSyncApi {}

void main() {
  test('fetches through the API and commits into the repository', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = RecipesRepository(db);
    await repo.applyPull(upserts: [recipeDto(id: 'old')], removeIds: {});
    final api = _MockApi();
    final page = RecipeSyncPage(serverTime: DateTime.utc(2026), items: [recipeDto(id: 'new')], liveIds: const ['new']);
    when(() => api.fetch(changedSince: null)).thenAnswer((_) async => page);
    final resource = RecipesSyncResource(api, repo);

    final batch = await resource.fetchChanges(null);
    await resource.commit(batches: [batch], removeIds: {'old'});

    expect(batch.itemIds, ['new']);
    expect(await repo.allIds(), {'new'});
  });
}
```

- [ ] **Step 2: `drift_sync_state_store.dart`**

```dart
import 'dart:convert';

import 'package:drift/drift.dart';

import '../db/app_database.dart';
import 'sync_ports.dart';

/// Watermarks are stored as ISO strings (microsecond precision; drift's DateTime column keeps only seconds).
class DriftSyncStateStore implements SyncStateStore {
  DriftSyncStateStore(this._db);

  static const _metaKey = 'meta';
  final AppDatabase _db;

  @override
  Future<SyncMeta> readMeta() async {
    final raw = await _read(_metaKey);
    return raw == null ? const SyncMeta() : SyncMeta.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  @override
  Future<void> writeMeta(SyncMeta meta) => _write(_metaKey, jsonEncode(meta.toJson()));

  @override
  Future<DateTime?> readWatermark(String kind) async {
    final raw = await _read('watermark.$kind');
    return raw == null ? null : DateTime.parse(raw).toUtc();
  }

  @override
  Future<void> writeWatermark(String kind, DateTime value) =>
      _write('watermark.$kind', value.toUtc().toIso8601String());

  Future<String?> _read(String key) async =>
      (await (_db.select(_db.syncStates)..where((s) => s.key.equals(key))).getSingleOrNull())?.value;

  Future<void> _write(String key, String value) =>
      _db.into(_db.syncStates).insertOnConflictUpdate(SyncStatesCompanion.insert(key: key, value: Value(value)));
}
```

- [ ] **Step 3: `recipes_sync_resource.dart`**

```dart
import '../../../core/sync/sync_ports.dart';
import '../api/recipe_dto.dart';
import '../api/recipes_sync_api.dart';
import 'recipes_repository.dart';

class RecipesSyncResource implements SyncResource {
  RecipesSyncResource(this._api, this._repository);

  final RecipesSyncApi _api;
  final RecipesRepository _repository;

  @override
  String get kind => 'recipes';

  @override
  Future<PullBatch> fetchChanges(DateTime? changedSince) async =>
      _toBatch(await _api.fetch(changedSince: changedSince));

  @override
  Future<PullBatch> fetchByIds(List<String> ids) async => _toBatch(await _api.fetch(ids: ids));

  @override
  Future<Set<String>> localIds() => _repository.allIds();

  @override
  Future<void> commit({required List<PullBatch> batches, required Set<String> removeIds}) =>
      _repository.applyPull(
        upserts: [for (final b in batches) ...b.payload as List<RecipeDto>],
        removeIds: removeIds,
      );

  PullBatch _toBatch(RecipeSyncPage page) => PullBatch(
        serverTime: page.serverTime,
        itemIds: [for (final r in page.items) r.id],
        liveIds: page.liveIds,
        payload: page.items,
      );
}
```

- [ ] **Step 4:** `flutter test test/core/sync test/features/recipes/data` → passed. Commit `feat(flutter): persist sync state in drift and wire recipes as a sync resource`.

### Task 16: Settings + providers wiring + status text

**Files:** Create `lib/core/settings/app_settings.dart`, `lib/core/settings/settings_providers.dart`, `lib/core/sync/sync_providers.dart`, `lib/core/sync/sync_status_text.dart`, `lib/features/recipes/providers/recipes_providers.dart`, `lib/core/l10n/error_messages.dart`; Test `test/core/settings/settings_test.dart`, `test/core/sync/sync_status_text_test.dart`, `test/core/l10n/error_messages_test.dart`

- [ ] **Step 1: Failing tests**

`test/core/settings/settings_test.dart`:

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipes_flutter/core/settings/settings_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<ProviderContainer> _container(Map<String, Object> values) async {
  SharedPreferences.setMockInitialValues(values);
  final prefs = await SharedPreferences.getInstance();
  return ProviderContainer(overrides: [sharedPreferencesProvider.overrideWithValue(prefs)]);
}

void main() {
  test('defaults: Bulgarian, 6 hours', () async {
    final c = await _container({});
    addTearDown(c.dispose);
    expect(c.read(settingsProvider).languageCode, 'bg');
    expect(c.read(settingsProvider).pullIntervalHours, 6);
  });

  test('out-of-range interval falls back to 6', () async {
    final c = await _container({'settings.pullIntervalHours': 99});
    addTearDown(c.dispose);
    expect(c.read(settingsProvider).pullIntervalHours, 6);
  });

  test('changes are persisted', () async {
    final c = await _container({});
    addTearDown(c.dispose);
    await c.read(settingsProvider.notifier).setLanguage('en');
    await c.read(settingsProvider.notifier).setPullIntervalHours(12);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('settings.language'), 'en');
    expect(prefs.getInt('settings.pullIntervalHours'), 12);
  });
}
```

`test/core/sync/sync_status_text_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:recipes_flutter/core/l10n/app_localizations_en.dart';
import 'package:recipes_flutter/core/sync/sync_ports.dart';
import 'package:recipes_flutter/core/sync/sync_status_text.dart';

void main() {
  final l10n = AppLocalizationsEn();
  final now = DateTime.utc(2026, 12, 6, 12);

  String text(SyncMeta meta, {bool running = false}) => syncStatusText(l10n, meta, now, running: running);

  test('running wins', () => expect(text(const SyncMeta(), running: true), 'Syncing…'));
  test('never synced', () => expect(text(const SyncMeta()), 'Not synced yet'));
  test('sign-in needed', () => expect(text(const SyncMeta(lastOutcome: SyncOutcome.signInNeeded)), 'Sign in again to sync'));
  test('failed', () => expect(text(const SyncMeta(lastOutcome: SyncOutcome.failed)), 'Sync failed — will retry later'));
  test('minutes, hours, days ago', () {
    expect(text(SyncMeta(lastSuccessAt: now.subtract(const Duration(minutes: 5)))), 'Synced 5 min ago');
    expect(text(SyncMeta(lastSuccessAt: now.subtract(const Duration(hours: 2)))), 'Synced 2 h ago');
    expect(text(SyncMeta(lastSuccessAt: now.subtract(const Duration(days: 3)))), 'Synced 3 days ago');
  });
}
```

`test/core/l10n/error_messages_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:recipes_flutter/core/api/api_exceptions.dart';
import 'package:recipes_flutter/core/l10n/app_localizations_en.dart';
import 'package:recipes_flutter/core/l10n/error_messages.dart';

void main() {
  final l10n = AppLocalizationsEn();

  test('known codes are translated', () {
    expect(errorMessage(l10n, const UnauthorizedException(code: 'InvalidCredentials')), 'Wrong email or password.');
    expect(errorMessage(l10n, const ApiProblemException(statusCode: 409, code: 'EmailExists')),
        'An account with this email already exists.');
  });

  test('validation errors show the first message', () {
    expect(
      errorMessage(l10n, const ApiProblemException(statusCode: 400, validationErrors: {'Email': ['Bad email']})),
      'Bad email',
    );
  });

  test('unknown server text falls through raw', () {
    expect(errorMessage(l10n, const ApiProblemException(statusCode: 500, detail: 'Boom')), 'Boom');
  });

  test('network and waking', () {
    expect(errorMessage(l10n, const NetworkException()), l10n.errorsNetwork);
    expect(errorMessage(l10n, const ServerUnavailableException()), l10n.errorsServerWaking);
  });
}
```

- [ ] **Step 2: `app_settings.dart`**

```dart
class AppSettings {
  const AppSettings({this.languageCode = 'bg', this.pullIntervalHours = 6});

  static const minPullIntervalHours = 1;
  static const maxPullIntervalHours = 24;

  final String languageCode;
  final int pullIntervalHours;

  AppSettings copyWith({String? languageCode, int? pullIntervalHours}) => AppSettings(
        languageCode: languageCode ?? this.languageCode,
        pullIntervalHours: pullIntervalHours ?? this.pullIntervalHours,
      );
}
```

- [ ] **Step 3: `settings_providers.dart`**

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_settings.dart';

/// Overridden in main() with the loaded instance.
final sharedPreferencesProvider = Provider<SharedPreferences>((ref) => throw UnimplementedError('override in main'));

final settingsProvider = NotifierProvider<SettingsController, AppSettings>(SettingsController.new);

/// Device-wide (not per user): app language and how often to check for server changes.
class SettingsController extends Notifier<AppSettings> {
  static const _languageKey = 'settings.language';
  static const _intervalKey = 'settings.pullIntervalHours';

  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);

  @override
  AppSettings build() {
    final language = _prefs.getString(_languageKey);
    final hours = _prefs.getInt(_intervalKey);
    final validHours = hours != null &&
        hours >= AppSettings.minPullIntervalHours &&
        hours <= AppSettings.maxPullIntervalHours;
    return AppSettings(
      languageCode: language == 'en' ? 'en' : 'bg',
      pullIntervalHours: validHours ? hours : 6,
    );
  }

  Future<void> setLanguage(String code) async {
    await _prefs.setString(_languageKey, code);
    state = state.copyWith(languageCode: code);
  }

  Future<void> setPullIntervalHours(int hours) async {
    await _prefs.setInt(_intervalKey, hours);
    state = state.copyWith(pullIntervalHours: hours);
  }
}
```

- [ ] **Step 4: `sync_status_text.dart`**

```dart
import '../l10n/app_localizations.dart';
import 'sync_ports.dart';

String syncStatusText(AppLocalizations l10n, SyncMeta meta, DateTime now, {required bool running}) {
  if (running) return l10n.syncRunning;
  switch (meta.lastOutcome) {
    case SyncOutcome.signInNeeded:
      return l10n.syncSignInNeeded;
    case SyncOutcome.failed:
      return l10n.syncFailed;
    case SyncOutcome.synced:
    case null:
      break;
  }
  final last = meta.lastSuccessAt;
  if (last == null) return l10n.syncNever;
  final ago = now.difference(last);
  if (ago.inHours < 1) return l10n.syncMinutesAgo(ago.inMinutes.clamp(0, 59));
  if (ago.inDays < 1) return l10n.syncHoursAgo(ago.inHours);
  return l10n.syncDaysAgo(ago.inDays);
}
```

- [ ] **Step 5: `error_messages.dart`**

```dart
import '../api/api_exceptions.dart';
import 'app_localizations.dart';

/// Known backend codes → translated text; unknown server messages fall through raw (same rule as the web apps).
String errorMessage(AppLocalizations l10n, Object error) => switch (error) {
      NetworkException() => l10n.errorsNetwork,
      ServerUnavailableException() => l10n.errorsServerWaking,
      UnauthorizedException(:final code) => _byCode(l10n, code) ?? l10n.errorsSessionExpired,
      ApiProblemException(:final code, :final detail, :final validationErrors) => _byCode(l10n, code) ??
          (validationErrors.isNotEmpty ? validationErrors.values.first.first : null) ??
          detail ??
          l10n.errorsUnknown,
      _ => l10n.errorsUnknown,
    };

String? _byCode(AppLocalizations l10n, String? code) => switch (code) {
      'Recipe.NotFound' => l10n.errorsRecipeNotFound,
      'AuthRequired' => l10n.errorsAuthRequired,
      'InvalidCredentials' => l10n.errorsInvalidCredentials,
      'EmailExists' => l10n.errorsEmailExists,
      'AuthProviderMismatch' => l10n.errorsAuthProviderMismatch,
      'SessionExpired' => l10n.errorsSessionExpired,
      'NotAMember' => l10n.errorsNotAMember,
      _ => null,
    };
```

- [ ] **Step 6: `sync_providers.dart`**

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/recipes/api/recipes_sync_api.dart';
import '../../features/recipes/data/recipes_sync_resource.dart';
import '../../features/recipes/providers/recipes_providers.dart';
import '../api/api_providers.dart';
import '../auth/auth_providers.dart';
import '../db/app_database.dart';
import '../settings/settings_providers.dart';
import 'drift_sync_state_store.dart';
import 'sync_engine.dart';
import 'sync_ports.dart';
import 'sync_schedule.dart';

/// The signed-in user's database. Only read from screens behind the auth redirect.
final databaseProvider = Provider<AppDatabase>((ref) {
  final userId = ref.watch(sessionProvider.select((s) => s?.userId));
  if (userId == null) throw StateError('No signed-in user');
  final db = AppDatabase.forUser(userId);
  ref.onDispose(db.close);
  return db;
});

final syncStateStoreProvider = Provider<SyncStateStore>((ref) => DriftSyncStateStore(ref.watch(databaseProvider)));

final syncEngineProvider = Provider<SyncEngine>((ref) {
  final hours = ref.watch(settingsProvider.select((s) => s.pullIntervalHours));
  return SyncEngine(
    resources: [
      RecipesSyncResource(RecipesSyncApi(ref.watch(apiClientProvider)), ref.watch(recipesRepositoryProvider)),
    ],
    state: ref.watch(syncStateStoreProvider),
    schedule: SyncSchedule(interval: Duration(hours: hours)),
  );
});

class SyncStatus {
  const SyncStatus({required this.meta, this.running = false});

  final SyncMeta meta;
  final bool running;
}

final syncControllerProvider = AsyncNotifierProvider<SyncController, SyncStatus>(SyncController.new);

class SyncController extends AsyncNotifier<SyncStatus> {
  @override
  Future<SyncStatus> build() async => SyncStatus(meta: await ref.watch(syncStateStoreProvider).readMeta());

  /// [manual] = pull-to-refresh / "Sync now": ignores the schedule and back-off.
  Future<SyncRunResult> sync({bool manual = false}) async {
    final store = ref.read(syncStateStoreProvider);
    state = AsyncData(SyncStatus(meta: state.value?.meta ?? await store.readMeta(), running: manual));
    final result = await ref.read(syncEngineProvider).run(manual: manual);
    state = AsyncData(SyncStatus(meta: await store.readMeta()));
    return result;
  }
}
```

- [ ] **Step 7: `recipes_providers.dart`**

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/sync/sync_providers.dart';
import '../data/recipes_repository.dart';

final recipesRepositoryProvider = Provider<RecipesRepository>((ref) => RecipesRepository(ref.watch(databaseProvider)));

final recipeListProvider = StreamProvider<List<RecipeListItem>>((ref) => ref.watch(recipesRepositoryProvider).watchAll());

final recipeDetailProvider = StreamProvider.family<RecipeDetail?, String>(
  (ref, id) => ref.watch(recipesRepositoryProvider).watchDetail(id),
);
```

- [ ] **Step 8:** `flutter test test/core` → all passed; `flutter analyze` clean. Commit `feat(flutter): add settings, sync providers and status/error text`.

### Task 17: Theme, router, app shell, lifecycle trigger, main

**Files:** Create `lib/core/theme/app_theme.dart`, `lib/core/sync/sync_lifecycle_trigger.dart`, `lib/core/sync/sync_status_line.dart`, `lib/core/routing/router.dart`, `lib/app.dart`; Replace `lib/main.dart`

- [ ] **Step 1: `app_theme.dart`**

```dart
import 'package:flutter/material.dart';

const _seed = Color(0xFF2E7D32);

ThemeData buildLightTheme() => ThemeData(colorSchemeSeed: _seed, useMaterial3: true);

ThemeData buildDarkTheme() => ThemeData(colorSchemeSeed: _seed, brightness: Brightness.dark, useMaterial3: true);
```

- [ ] **Step 2: `sync_lifecycle_trigger.dart`**

```dart
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'sync_providers.dart';

/// Runs an automatic (schedule-checked) sync when the signed-in area opens and on every resume. No timers.
class SyncLifecycleTrigger extends ConsumerStatefulWidget {
  const SyncLifecycleTrigger({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<SyncLifecycleTrigger> createState() => _SyncLifecycleTriggerState();
}

class _SyncLifecycleTriggerState extends ConsumerState<SyncLifecycleTrigger> {
  late final AppLifecycleListener _listener;

  @override
  void initState() {
    super.initState();
    _listener = AppLifecycleListener(onResume: _sync);
    WidgetsBinding.instance.addPostFrameCallback((_) => _sync());
  }

  void _sync() {
    if (mounted) ref.read(syncControllerProvider.notifier).sync();
  }

  @override
  void dispose() {
    _listener.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
```

- [ ] **Step 3: `sync_status_line.dart`**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_providers.dart';
import '../l10n/app_localizations.dart';
import 'sync_ports.dart';
import 'sync_providers.dart';
import 'sync_status_text.dart';

class SyncStatusLine extends ConsumerWidget {
  const SyncStatusLine({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final status = ref.watch(syncControllerProvider).value;
    if (status == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final text = syncStatusText(l10n, status.meta, DateTime.now().toUtc(), running: status.running);
    final needsSignIn = status.meta.lastOutcome == SyncOutcome.signInNeeded && !status.running;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(text, style: theme.textTheme.bodySmall, key: const Key('sync-status'))),
          if (needsSignIn)
            TextButton(
              onPressed: () => ref.read(sessionProvider.notifier).logout(),
              child: Text(l10n.syncSignInAction),
            ),
        ],
      ),
    );
  }
}
```

- [ ] **Step 4: `router.dart`**

```dart
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/screens/login_screen.dart';
import '../../features/auth/screens/register_screen.dart';
import '../../features/recipes/screens/recipe_detail_screen.dart';
import '../../features/recipes/screens/recipe_list_screen.dart';
import '../../features/settings/screens/settings_screen.dart';
import '../auth/auth_providers.dart';
import '../sync/sync_lifecycle_trigger.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final signedIn = ValueNotifier<bool>(ref.read(sessionProvider) != null);
  ref.listen(sessionProvider, (_, next) => signedIn.value = next != null);
  ref.onDispose(signedIn.dispose);

  return GoRouter(
    initialLocation: '/recipes',
    refreshListenable: signedIn,
    redirect: (context, state) {
      final atAuth = state.matchedLocation == '/login' || state.matchedLocation == '/register';
      if (!signedIn.value) return atAuth ? null : '/login';
      return atAuth ? '/recipes' : null;
    },
    routes: [
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(path: '/register', builder: (_, _) => const RegisterScreen()),
      ShellRoute(
        builder: (_, _, child) => SyncLifecycleTrigger(child: child),
        routes: [
          GoRoute(
            path: '/recipes',
            builder: (_, _) => const RecipeListScreen(),
            routes: [
              GoRoute(path: ':id', builder: (_, state) => RecipeDetailScreen(recipeId: state.pathParameters['id']!)),
            ],
          ),
          GoRoute(path: '/settings', builder: (_, _) => const SettingsScreen()),
        ],
      ),
    ],
  );
});
```

- [ ] **Step 5: `app.dart`**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/l10n/app_localizations.dart';
import 'core/routing/router.dart';
import 'core/settings/settings_providers.dart';
import 'core/theme/app_theme.dart';

class RecipesApp extends ConsumerWidget {
  const RecipesApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final language = ref.watch(settingsProvider.select((s) => s.languageCode));
    return MaterialApp.router(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      locale: Locale(language),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      theme: buildLightTheme(),
      darkTheme: buildDarkTheme(),
      routerConfig: ref.watch(routerProvider),
    );
  }
}
```

- [ ] **Step 6: `main.dart`**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/auth/auth_providers.dart';
import 'core/auth/session_storage.dart';
import 'core/settings/settings_providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final storage = SecureSessionStorage(const FlutterSecureStorage());
  // An expired token still opens the app: local data stays readable; sync will ask to sign in.
  final session = await storage.read();

  runApp(ProviderScope(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      sessionStorageProvider.overrideWithValue(storage),
      initialSessionProvider.overrideWithValue(session),
    ],
    child: const RecipesApp(),
  ));
}
```

- [ ] **Step 7:** This task compiles only together with Tasks 18–21 (screens). Implement those, then run `flutter analyze`, and commit Tasks 17–21 together as `feat(flutter): add app shell, routing, sign-in, recipes and settings screens` — or commit after each screen with stub screens. Prefer: create the four screen files from Tasks 18–21 first, then this task's files.

### Task 18: Auth validators + Login/Register screens

**Files:** Create `lib/features/auth/logic/auth_validators.dart`, `lib/features/auth/screens/login_screen.dart`, `lib/features/auth/screens/register_screen.dart`; Test `test/features/auth/auth_validators_test.dart`, `test/features/auth/login_screen_test.dart`; shared `test/support/pump_app.dart`

- [ ] **Step 1: Test harness `test/support/pump_app.dart`**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipes_flutter/core/l10n/app_localizations.dart';

Future<void> pumpScreen(WidgetTester tester, Widget screen, {List overrides = const [], String locale = 'en'}) async {
  await tester.pumpWidget(ProviderScope(
    overrides: [...overrides],
    child: MaterialApp(
      locale: Locale(locale),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: screen,
    ),
  ));
  await tester.pump();
}
```

- [ ] **Step 2: Failing tests**

`test/features/auth/auth_validators_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:recipes_flutter/core/l10n/app_localizations_en.dart';
import 'package:recipes_flutter/features/auth/logic/auth_validators.dart';

void main() {
  final l10n = AppLocalizationsEn();

  test('required', () {
    expect(validateRequired(l10n, ' '), l10n.validationRequired);
    expect(validateRequired(l10n, 'x'), isNull);
  });

  test('email accepts demo@local and rejects garbage', () {
    expect(validateEmail(l10n, 'demo@local'), isNull);
    expect(validateEmail(l10n, 'nope'), l10n.validationEmail);
  });

  test('new password rules match the web apps', () {
    expect(validateNewPassword(l10n, 'abc1'), l10n.validationMinLength(8));
    expect(validateNewPassword(l10n, '12345678'), l10n.validationPasswordLetter);
    expect(validateNewPassword(l10n, 'abcdefgh'), l10n.validationPasswordDigit);
    expect(validateNewPassword(l10n, 'abcdefg1'), isNull);
  });

  test('display name max 100', () {
    expect(validateDisplayName(l10n, 'a' * 101), l10n.validationMaxLength(100));
  });
}
```

`test/features/auth/login_screen_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:recipes_flutter/core/api/api_exceptions.dart';
import 'package:recipes_flutter/core/auth/auth_api.dart';
import 'package:recipes_flutter/core/auth/auth_providers.dart';
import 'package:recipes_flutter/core/auth/session.dart';
import 'package:recipes_flutter/core/auth/session_storage.dart';
import 'package:recipes_flutter/features/auth/screens/login_screen.dart';

import '../../support/pump_app.dart';

class _MockAuthApi extends Mock implements AuthApi {}

class _NullStorage implements SessionStorage {
  @override
  Future<Session?> read() async => null;
  @override
  Future<void> write(Session session) async {}
  @override
  Future<void> clear() async {}
}

void main() {
  testWidgets('empty submit shows required errors', (tester) async {
    await pumpScreen(tester, const LoginScreen(), overrides: [
      authApiProvider.overrideWithValue(_MockAuthApi()),
      sessionStorageProvider.overrideWithValue(_NullStorage()),
    ]);

    await tester.tap(find.byKey(const Key('login-submit')));
    await tester.pump();

    expect(find.text('This field is required.'), findsNWidgets(2));
  });

  testWidgets('wrong credentials show the translated backend error', (tester) async {
    final api = _MockAuthApi();
    when(() => api.login(any(), any())).thenThrow(const UnauthorizedException(code: 'InvalidCredentials'));
    await pumpScreen(tester, const LoginScreen(), overrides: [
      authApiProvider.overrideWithValue(api),
      sessionStorageProvider.overrideWithValue(_NullStorage()),
    ]);

    await tester.enterText(find.byKey(const Key('login-email')), 'demo@local');
    await tester.enterText(find.byKey(const Key('login-password')), 'bad');
    await tester.tap(find.byKey(const Key('login-submit')));
    await tester.pumpAndSettle();

    expect(find.text('Wrong email or password.'), findsOneWidget);
  });
}
```

- [ ] **Step 3: `auth_validators.dart`**

```dart
import '../../../core/l10n/app_localizations.dart';

final _email = RegExp(r'^[^@\s]+@[^@\s]+$');

String? validateRequired(AppLocalizations l10n, String? value) =>
    (value == null || value.trim().isEmpty) ? l10n.validationRequired : null;

/// Lenient on purpose: the seeded `demo@local` account has no TLD.
String? validateEmail(AppLocalizations l10n, String? value) =>
    validateRequired(l10n, value) ?? (_email.hasMatch(value!.trim()) ? null : l10n.validationEmail);

/// Same rules as the React/Angular register forms.
String? validateNewPassword(AppLocalizations l10n, String? value) {
  final v = value ?? '';
  if (v.length < 8) return l10n.validationMinLength(8);
  if (!RegExp(r'[a-zA-Z]').hasMatch(v)) return l10n.validationPasswordLetter;
  if (!RegExp(r'[0-9]').hasMatch(v)) return l10n.validationPasswordDigit;
  return null;
}

String? validateDisplayName(AppLocalizations l10n, String? value) =>
    validateRequired(l10n, value) ?? (value!.length > 100 ? l10n.validationMaxLength(100) : null);
```

- [ ] **Step 4: `login_screen.dart`**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/auth/auth_providers.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/l10n/error_messages.dart';
import '../logic/auth_validators.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final l10n = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(sessionProvider.notifier).login(_email.text.trim(), _password.text);
    } catch (e) {
      if (mounted) setState(() => _error = errorMessage(l10n, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.authWelcomeBack)),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              TextFormField(
                key: const Key('login-email'),
                controller: _email,
                decoration: InputDecoration(labelText: l10n.authEmail),
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                validator: (v) => validateEmail(l10n, v),
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('login-password'),
                controller: _password,
                decoration: InputDecoration(labelText: l10n.authPassword),
                obscureText: true,
                autofillHints: const [AutofillHints.password],
                validator: (v) => validateRequired(l10n, v),
                onFieldSubmitted: (_) => _submit(),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ],
              const SizedBox(height: 20),
              FilledButton(
                key: const Key('login-submit'),
                onPressed: _busy ? null : _submit,
                child: _busy
                    ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(l10n.authSignIn),
              ),
              TextButton(
                onPressed: () => context.go('/register'),
                child: Text('${l10n.authNoAccount} ${l10n.authSignUp}'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
```

- [ ] **Step 5: `register_screen.dart`**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/auth/auth_providers.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/l10n/error_messages.dart';
import '../logic/auth_validators.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _displayName = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _displayName.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final l10n = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(sessionProvider.notifier)
          .register(_email.text.trim(), _password.text, _displayName.text.trim());
    } catch (e) {
      if (mounted) setState(() => _error = errorMessage(l10n, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.authWelcome)),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              TextFormField(
                key: const Key('register-name'),
                controller: _displayName,
                decoration: InputDecoration(labelText: l10n.authDisplayName),
                autofillHints: const [AutofillHints.name],
                validator: (v) => validateDisplayName(l10n, v),
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('register-email'),
                controller: _email,
                decoration: InputDecoration(labelText: l10n.authEmail),
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                validator: (v) => validateEmail(l10n, v),
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('register-password'),
                controller: _password,
                decoration: InputDecoration(labelText: l10n.authPassword),
                obscureText: true,
                autofillHints: const [AutofillHints.newPassword],
                validator: (v) => validateNewPassword(l10n, v),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ],
              const SizedBox(height: 20),
              FilledButton(
                key: const Key('register-submit'),
                onPressed: _busy ? null : _submit,
                child: _busy
                    ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(l10n.authSignUp),
              ),
              TextButton(
                onPressed: () => context.go('/login'),
                child: Text('${l10n.authHaveAccount} ${l10n.authSignIn}'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
```

- [ ] **Step 6:** `flutter test test/features/auth` → passed.

### Task 19: Recipe list screen

**Files:** Create `lib/features/recipes/screens/recipe_list_screen.dart`, `lib/features/recipes/widgets/recipe_image.dart`; Test `test/features/recipes/screens/recipe_list_screen_test.dart`

- [ ] **Step 1: Failing widget tests**

```dart
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipes_flutter/core/db/app_database.dart';
import 'package:recipes_flutter/core/sync/sync_engine.dart';
import 'package:recipes_flutter/core/sync/sync_ports.dart';
import 'package:recipes_flutter/core/sync/sync_providers.dart';
import 'package:recipes_flutter/features/recipes/data/recipes_repository.dart';
import 'package:recipes_flutter/features/recipes/providers/recipes_providers.dart';
import 'package:recipes_flutter/features/recipes/screens/recipe_list_screen.dart';

import '../../../support/pump_app.dart';
import '../../../support/recipe_fixtures.dart';

class _FakeSyncController extends SyncController {
  _FakeSyncController(this.meta);
  final SyncMeta meta;
  int manualRuns = 0;

  @override
  Future<SyncStatus> build() async => SyncStatus(meta: meta);

  @override
  Future<SyncRunResult> sync({bool manual = false}) async {
    if (manual) manualRuns++;
    return const SyncRunResult(SyncRunStatus.synced);
  }
}

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<void> pump(WidgetTester tester, {SyncMeta meta = const SyncMeta()}) => pumpScreen(
        tester,
        const RecipeListScreen(),
        overrides: [
          recipesRepositoryProvider.overrideWithValue(RecipesRepository(db)),
          syncControllerProvider.overrideWith(() => _FakeSyncController(meta)),
        ],
      );

  testWidgets('shows recipes and filters by ingredient', (tester) async {
    await RecipesRepository(db).applyPull(upserts: [
      recipeDto(id: '1', name: 'Soup', ingredients: ['Carrot']),
      recipeDto(id: '2', name: 'Salad', ingredients: ['Feta']),
    ], removeIds: {});

    await pump(tester, meta: SyncMeta(lastSuccessAt: DateTime.now().toUtc()));
    await tester.pumpAndSettle();
    expect(find.text('Soup'), findsOneWidget);
    expect(find.text('Salad'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('recipe-search')), 'feta');
    await tester.pumpAndSettle();
    expect(find.text('Soup'), findsNothing);
    expect(find.text('Salad'), findsOneWidget);
  });

  testWidgets('empty after a successful sync shows the empty state', (tester) async {
    await pump(tester, meta: SyncMeta(lastSuccessAt: DateTime.now().toUtc()));
    await tester.pumpAndSettle();
    expect(find.text('No recipes yet.'), findsOneWidget);
  });

  testWidgets('empty before any sync shows loading', (tester) async {
    await pump(tester);
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('empty after a failed first sync shows error with retry', (tester) async {
    await pump(tester, meta: const SyncMeta(lastOutcome: SyncOutcome.failed));
    await tester.pumpAndSettle();
    expect(find.text('Retry'), findsOneWidget);
  });
}
```

- [ ] **Step 2: `recipe_image.dart`**

```dart
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

/// Disk-cached so images viewed once are available offline.
class RecipeImage extends StatelessWidget {
  const RecipeImage({super.key, required this.url, this.size});

  final String? url;
  final double? size;

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      width: size,
      height: size,
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: const Icon(Icons.restaurant_menu),
    );
    final u = url;
    if (u == null || u.isEmpty) return placeholder;
    return CachedNetworkImage(
      imageUrl: u,
      width: size,
      height: size,
      fit: BoxFit.cover,
      placeholder: (_, _) => placeholder,
      errorWidget: (_, _, _) => placeholder,
    );
  }
}
```

- [ ] **Step 3: `recipe_list_screen.dart`**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/app_localizations.dart';
import '../../../core/sync/sync_ports.dart';
import '../../../core/sync/sync_providers.dart';
import '../../../core/sync/sync_status_line.dart';
import '../data/recipes_repository.dart';
import '../logic/recipe_search.dart';
import '../providers/recipes_providers.dart';
import '../widgets/recipe_image.dart';

class RecipeListScreen extends ConsumerStatefulWidget {
  const RecipeListScreen({super.key});

  @override
  ConsumerState<RecipeListScreen> createState() => _RecipeListScreenState();
}

class _RecipeListScreenState extends ConsumerState<RecipeListScreen> {
  String _query = '';

  Future<void> _refresh() => ref.read(syncControllerProvider.notifier).sync(manual: true);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final recipes = ref.watch(recipeListProvider);
    final sync = ref.watch(syncControllerProvider).value;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.recipesTitle),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            tooltip: l10n.navSettings,
            onPressed: () => context.go('/settings'),
          ),
        ],
      ),
      body: Column(
        children: [
          const SyncStatusLine(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              key: const Key('recipe-search'),
              decoration: InputDecoration(
                hintText: l10n.recipesSearchHint,
                prefixIcon: const Icon(Icons.search),
                border: const OutlineInputBorder(),
                isDense: true,
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _refresh,
              child: recipes.when(
                loading: () => const _Centered(child: CircularProgressIndicator()),
                error: (_, _) => _Centered(child: Text(l10n.errorsUnknown)),
                data: (items) => _body(context, l10n, items, sync),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(BuildContext context, AppLocalizations l10n, List<RecipeListItem> items, SyncStatus? sync) {
    if (items.isEmpty) {
      final meta = sync?.meta;
      final neverSynced = meta?.lastSuccessAt == null;
      if (neverSynced && meta?.lastOutcome == SyncOutcome.failed) {
        return _Centered(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(l10n.errorsNetwork, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton(onPressed: _refresh, child: Text(l10n.commonRetry)),
          ]),
        );
      }
      if (neverSynced) return const _Centered(child: CircularProgressIndicator());
      return _Centered(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(l10n.recipesNoRecipes, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Text(l10n.recipesNoRecipesDesc, textAlign: TextAlign.center),
        ]),
      );
    }

    final visible = filterRecipes(items, _query);
    if (visible.isEmpty) return _Centered(child: Text(l10n.recipesNoMatches));

    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount: visible.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (context, i) {
        final r = visible[i].recipe;
        return ListTile(
          leading: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: RecipeImage(url: r.imageUrl, size: 56),
          ),
          title: Text(r.name),
          subtitle: Text([
            l10n.enumsRecipeType('v${r.recipeType}'),
            l10n.enumsRecipeOrigin('v${r.origin}'),
            if (r.averageStars != null) '★ ${r.averageStars!.toStringAsFixed(1)} (${r.ratingCount})',
          ].join(' · ')),
          onTap: () => context.go('/recipes/${r.id}'),
        );
      },
    );
  }
}

/// Centered content that still allows pull-to-refresh.
class _Centered extends StatelessWidget {
  const _Centered({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: SizedBox(
            height: constraints.maxHeight,
            child: Center(child: Padding(padding: const EdgeInsets.all(24), child: child)),
          ),
        ),
      );
}
```

- [ ] **Step 4:** `flutter test test/features/recipes/screens/recipe_list_screen_test.dart` → passed.

### Task 20: Recipe detail screen

**Files:** Create `lib/features/recipes/screens/recipe_detail_screen.dart`; Test `test/features/recipes/screens/recipe_detail_screen_test.dart`

- [ ] **Step 1: Failing tests**

```dart
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipes_flutter/core/db/app_database.dart';
import 'package:recipes_flutter/features/recipes/data/recipes_repository.dart';
import 'package:recipes_flutter/features/recipes/providers/recipes_providers.dart';
import 'package:recipes_flutter/features/recipes/screens/recipe_detail_screen.dart';

import '../../../support/pump_app.dart';
import '../../../support/recipe_fixtures.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  testWidgets('shows ingredients, ordered steps and attributes', (tester) async {
    await RecipesRepository(db).applyPull(
      upserts: [recipeDto(name: 'Soup', ingredients: ['Carrot'], steps: ['Chop', 'Boil'])],
      removeIds: {},
    );

    await pumpScreen(tester, const RecipeDetailScreen(recipeId: 'r1'),
        overrides: [recipesRepositoryProvider.overrideWithValue(RecipesRepository(db))]);
    await tester.pumpAndSettle();

    expect(find.text('Soup'), findsOneWidget);
    expect(find.textContaining('Carrot'), findsOneWidget);
    expect(find.text('Chop'), findsOneWidget);
    expect(find.text('Boil'), findsOneWidget);
    expect(find.textContaining('Main dish'), findsOneWidget);
    expect(find.textContaining('Dinner'), findsOneWidget);
  });

  testWidgets('missing recipe shows not-found state', (tester) async {
    await pumpScreen(tester, const RecipeDetailScreen(recipeId: 'nope'),
        overrides: [recipesRepositoryProvider.overrideWithValue(RecipesRepository(db))]);
    await tester.pumpAndSettle();

    expect(find.text('This recipe is no longer available.'), findsOneWidget);
  });

  testWidgets('renders in Bulgarian', (tester) async {
    await RecipesRepository(db).applyPull(upserts: [recipeDto()], removeIds: {});

    await pumpScreen(tester, const RecipeDetailScreen(recipeId: 'r1'),
        locale: 'bg', overrides: [recipesRepositoryProvider.overrideWithValue(RecipesRepository(db))]);
    await tester.pumpAndSettle();

    expect(find.text('Съставки'), findsOneWidget);
    expect(find.textContaining('Основно ястие'), findsOneWidget);
  });
}
```

- [ ] **Step 2: `recipe_detail_screen.dart`**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/l10n/app_localizations.dart';
import '../data/recipes_repository.dart';
import '../providers/recipes_providers.dart';
import '../widgets/recipe_image.dart';

class RecipeDetailScreen extends ConsumerWidget {
  const RecipeDetailScreen({super.key, required this.recipeId});

  final String recipeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final detail = ref.watch(recipeDetailProvider(recipeId));

    return Scaffold(
      appBar: AppBar(title: Text(detail.value?.recipe.name ?? l10n.recipesTitle)),
      body: detail.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(child: Text(l10n.errorsUnknown)),
        data: (d) => d == null
            ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(l10n.recipesNotFound)))
            : _DetailBody(detail: d),
      ),
    );
  }
}

class _DetailBody extends StatelessWidget {
  const _DetailBody({required this.detail});

  final RecipeDetail detail;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final quantity = NumberFormat.decimalPattern(locale);
    final r = detail.recipe;
    final mealTypes = r.appropriateForMealTypes.split(',').where((s) => s.isNotEmpty);

    Widget section(String title) => Padding(
          padding: const EdgeInsets.only(top: 20, bottom: 8),
          child: Text(title, style: theme.textTheme.titleMedium),
        );

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (r.imageUrl != null)
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: AspectRatio(aspectRatio: 4 / 3, child: RecipeImage(url: r.imageUrl)),
          ),
        const SizedBox(height: 12),
        Text(r.name, style: theme.textTheme.headlineSmall),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          Chip(label: Text('${l10n.recipesType}: ${l10n.enumsRecipeType('v${r.recipeType}')}')),
          Chip(label: Text('${l10n.recipesOrigin}: ${l10n.enumsRecipeOrigin('v${r.origin}')}')),
          if (r.difficultyLevel != null)
            Chip(label: Text('${l10n.recipesDifficulty}: ${l10n.enumsDifficulty('v${r.difficultyLevel}')}')),
          Chip(label: Text('${l10n.recipesSeasonality}: ${l10n.enumsSeason('v${r.seasonality}')}')),
          Chip(label: Text('${l10n.recipesMealsPerCook}: ${r.mealsPerCook}')),
          if (mealTypes.isNotEmpty)
            Chip(
              label: Text('${l10n.recipesAppropriateFor}: '
                  '${mealTypes.map((m) => l10n.enumsMealType('v$m')).join(', ')}'),
            ),
        ]),
        section(l10n.recipesIngredients),
        if (detail.ingredients.isEmpty) Text(l10n.recipesNoIngredients),
        for (final i in detail.ingredients)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Text('• ${i.name} — ${quantity.format(i.quantity)} ${i.unit}'.trimRight()),
          ),
        section(l10n.recipesSteps),
        if (detail.steps.isEmpty) Text(l10n.recipesNoSteps),
        for (final s in detail.steps)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: CircleAvatar(radius: 14, child: Text('${s.stepOrder}')),
            title: Text(s.instruction),
          ),
        section(l10n.ratingsTitle),
        Text(r.averageStars == null
            ? l10n.ratingsNoRatings
            : '★ ${r.averageStars!.toStringAsFixed(1)} · ${l10n.ratingsCount(r.ratingCount)}'),
        if (r.myRatingStars != null) Text('${l10n.ratingsYourRating}: ${'★' * r.myRatingStars!}'),
        for (final rating in detail.ratings)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('★' * rating.stars),
            subtitle: rating.comment == null ? null : Text(rating.comment!),
            trailing: Text(DateFormat.yMd(locale).format(rating.createdAt.toLocal())),
          ),
      ],
    );
  }
}
```

- [ ] **Step 3:** `flutter test test/features/recipes/screens/recipe_detail_screen_test.dart` → passed.

### Task 21: Settings screen

**Files:** Create `lib/features/settings/screens/settings_screen.dart`; Test `test/features/settings/settings_screen_test.dart`

- [ ] **Step 1: Failing test**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipes_flutter/core/settings/settings_providers.dart';
import 'package:recipes_flutter/core/sync/sync_engine.dart';
import 'package:recipes_flutter/core/sync/sync_ports.dart';
import 'package:recipes_flutter/core/sync/sync_providers.dart';
import 'package:recipes_flutter/features/settings/screens/settings_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/pump_app.dart';

class _FakeSyncController extends SyncController {
  int manualRuns = 0;

  @override
  Future<SyncStatus> build() async => const SyncStatus(meta: SyncMeta());

  @override
  Future<SyncRunResult> sync({bool manual = false}) async {
    if (manual) manualRuns++;
    return const SyncRunResult(SyncRunStatus.synced);
  }
}

void main() {
  testWidgets('switching language persists and Sync now runs a manual sync', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final controller = _FakeSyncController();

    await pumpScreen(tester, const SettingsScreen(), overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      syncControllerProvider.overrideWith(() => controller),
    ]);
    await tester.pumpAndSettle();

    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(prefs.getString('settings.language'), 'en');

    await tester.tap(find.byKey(const Key('sync-now')));
    await tester.pumpAndSettle();
    expect(controller.manualRuns, 1);
  });
}
```

- [ ] **Step 2: `settings_screen.dart`**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_providers.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/settings/app_settings.dart';
import '../../../core/settings/settings_providers.dart';
import '../../../core/sync/sync_providers.dart';
import '../../../core/sync/sync_status_line.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  static const _intervals = [1, 3, 6, 12, 24];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final controller = ref.read(settingsProvider.notifier);
    final running = ref.watch(syncControllerProvider).value?.running ?? false;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsTitle)),
      body: ListView(
        children: [
          ListTile(title: Text(l10n.settingsLanguage)),
          RadioGroup<String>(
            groupValue: settings.languageCode,
            onChanged: (v) => controller.setLanguage(v!),
            child: Column(children: [
              RadioListTile(value: 'bg', title: Text(l10n.settingsLanguageBg)),
              RadioListTile(value: 'en', title: Text(l10n.settingsLanguageEn)),
            ]),
          ),
          const Divider(),
          ListTile(title: Text(l10n.settingsSync)),
          const SyncStatusLine(),
          ListTile(
            title: Text(l10n.settingsPullInterval),
            trailing: DropdownButton<int>(
              value: _intervals.contains(settings.pullIntervalHours) ? settings.pullIntervalHours : 6,
              items: [
                for (final h in _intervals)
                  if (h >= AppSettings.minPullIntervalHours && h <= AppSettings.maxPullIntervalHours)
                    DropdownMenuItem(value: h, child: Text(l10n.settingsHours(h))),
              ],
              onChanged: (h) => controller.setPullIntervalHours(h!),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: FilledButton.tonalIcon(
              key: const Key('sync-now'),
              onPressed: running ? null : () => ref.read(syncControllerProvider.notifier).sync(manual: true),
              icon: const Icon(Icons.sync),
              label: Text(l10n.settingsSyncNow),
            ),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.logout),
            title: Text(l10n.authLogout),
            onTap: () => ref.read(sessionProvider.notifier).logout(),
          ),
        ],
      ),
    );
  }
}
```

(If `RadioGroup` is not available in the installed Flutter, use `RadioListTile` with `groupValue`/`onChanged` directly.)

- [ ] **Step 3: Verify + commit Tasks 17–21**

Run: `flutter analyze` → no issues; `flutter test` → all green.

```bash
git add FrontendFlutter
git commit -m "feat(flutter): add app shell, routing, sign-in, recipes and settings screens"
```

### Task 22: Build an APK

- [ ] **Step 1:** `flutter build apk --debug` → `✓ Built build/app/outputs/flutter-apk/app-debug.apk`.
- [ ] **Step 2:** If an emulator/device is available (`flutter devices`), run the manual checklist from the spec against `dotnet run --project Backend/src/Recipes.Api` (mock mode): log in as `demo@local`/`demo1234`; ~10 recipes appear; airplane mode → browse/search/detail still work; edit a recipe in the React app → pull-to-refresh shows it; delete on the web → gone after refresh; switch to English in Settings. Record results (or "not run: no device") in the verification note.

### Task 23: Docs

**Files:** Modify `CLAUDE.md`; Create `Docs/adr/0003-flutter-android-frontend.md`, `FrontendFlutter/README.md`

- [ ] **Step 1: ADR** — context (two web frontends; native voice input forbidden on web by VOICE-REQUIREMENTS V0.1; offline use in kitchen/shop), decision (third independent Flutter Android frontend, no shared source; offline-first with command outbox + `changedSince` pulls; additive backend sync fields; "ride an existing wake" schedule to protect the Azure SQL free tier), consequences (every feature now ×3; additive migrations per synced aggregate; FL-2..FL-10 roadmap in the FL-1 spec).
- [ ] **Step 2: `CLAUDE.md`** — Repository structure: add `/FrontendFlutter — Flutter Android app (offline-first, Riverpod, drift) — third independent frontend`. Commands: add a "Frontend (Flutter) — from /FrontendFlutter" block: `flutter pub get`, `dart run build_runner build --delete-conflicting-outputs`, `flutter gen-l10n`, `flutter analyze`, `flutter test`, `flutter run --dart-define=API_BASE_URL=http://10.0.2.2:5106`. Localization: add `FrontendFlutter/lib/core/l10n/app_{bg,en}.arb` (flattened camelCase keys; enums via ICU `select` with `v<int>` keys). Note the `http-lan` launch profile.
- [ ] **Step 3: `FrontendFlutter/README.md`** — the same commands, the emulator/physical-device base URL, and the per-user database note.
- [ ] **Step 4:** Commit `docs(flutter): add ADR 0003 and Flutter commands to CLAUDE.md`.

### Task 24: Final verification

- [ ] `dotnet build Backend/Recipes.sln` → success
- [ ] `dotnet test Backend/Recipes.sln` → green (note whether Docker tests ran)
- [ ] `cd FrontendFlutter && flutter analyze && flutter test` → no issues, green
- [ ] `/architecture-check` rules by hand: no `IRecipesDbContext` in `Recipes.Application/**` (new slice uses `IRecipeSyncReader`); no `Ingredient`/`RecipeStep` access outside `Recipe` traversal (mapper reads through `recipe.Ingredients`/`recipe.Steps`); new `SyncRecipesQuery` has `SyncRecipesValidator`; no AI usage.
- [ ] `cd Frontend && npm run build` and `cd FrontendAngular && npm run build` (web apps unaffected by the two appended DTO fields).
- [ ] Write the verification note at the end of the spec (what ran, what didn't, deploy checklist: apply `AddRecipeSyncFields`).

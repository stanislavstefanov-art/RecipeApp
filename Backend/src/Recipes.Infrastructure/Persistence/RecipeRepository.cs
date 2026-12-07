using Microsoft.EntityFrameworkCore;
using Recipes.Domain.Entities;
using Recipes.Domain.Primitives;
using Recipes.Domain.Repositories;

namespace Recipes.Infrastructure.Persistence;

public sealed class RecipeRepository : IRecipeRepository, IRecipeSyncReader, IRecipeChildIdLookup
{
    private readonly RecipesDbContext _db;

    public RecipeRepository(RecipesDbContext db)
    {
        _db = db;
    }

    public async Task<Recipe?> GetByIdAsync(RecipeId id, CancellationToken cancellationToken = default)
        => await _db.Recipes
            .Include(r => r.Ingredients)
            .Include(r => r.Steps)
            .Include(r => r.Ratings)
            .FirstOrDefaultAsync(r => r.Id == id, cancellationToken);

    public async Task<IReadOnlyList<Recipe>> GetAllAsync(CancellationToken cancellationToken = default)
    {
        // Sorted in memory: ordering by the converted Name column does not translate on the in-memory provider used by
        // local mock mode. Volumes are small on the free-tier app (same approach as GetByHouseholdIdsAsync).
        var all = await _db.Recipes
            .AsNoTracking()
            .ToListAsync(cancellationToken);
        return all.OrderBy(r => r.Name.Value, StringComparer.OrdinalIgnoreCase).ToList();
    }

    public async Task<IReadOnlyList<Recipe>> GetByHouseholdIdsAsync(
        IReadOnlyList<HouseholdId> householdIds,
        CancellationToken cancellationToken = default)
    {
        // EF Core can't translate any comparison against a nullable strongly-typed
        // ID with a value conversion — not r.HouseholdId != null, not Contains.
        // Filter entirely client-side. Volumes are small on the free-tier app.
        var ids = householdIds.Select(h => h.Value).ToHashSet();
        var all = await _db.Recipes
            .AsNoTracking()
            .Include(r => r.Ingredients)
            .Include(r => r.Ratings)
            .ToListAsync(cancellationToken);
        return all
            .Where(r => r.HouseholdId.HasValue && ids.Contains(r.HouseholdId.Value.Value))
            .OrderBy(r => r.Name.Value)
            .ToList();
    }

    public async Task<IReadOnlyList<Recipe>> SearchByIngredientNameAsync(
        string ingredientName, CancellationToken cancellationToken = default)
        => await _db.Recipes
            .AsNoTracking()
            .Where(r => r.Ingredients.Any(i => EF.Functions.Like(i.Name, $"%{ingredientName}%")))
            .OrderBy(r => EF.Property<string>(r, "Name"))
            .ToListAsync(cancellationToken);

    public void Add(Recipe recipe) => _db.Recipes.Add(recipe);

    public void Remove(Recipe recipe) => _db.Recipes.Remove(recipe);

    public void RemoveRange(IEnumerable<Recipe> recipes) => _db.Recipes.RemoveRange(recipes);

    public async Task SaveChangesAsync(CancellationToken cancellationToken = default)
        => await _db.SaveChangesAsync(cancellationToken);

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

    public Task<bool> IngredientIdUsedByOtherRecipeAsync(
        RecipeIngredientId id, RecipeId recipeId, CancellationToken cancellationToken = default)
        => _db.Ingredients.AsNoTracking().AnyAsync(i => i.Id == id && i.RecipeId != recipeId, cancellationToken);

    public Task<bool> StepIdUsedByOtherRecipeAsync(
        RecipeStepId id, RecipeId recipeId, CancellationToken cancellationToken = default)
        => _db.RecipeSteps.AsNoTracking().AnyAsync(s => s.Id == id && s.RecipeId != recipeId, cancellationToken);

    private IQueryable<Recipe> WithDetails() => _db.Recipes
        .AsNoTracking()
        .AsSplitQuery()
        .Include(r => r.Ingredients)
        .Include(r => r.Steps)
        .Include(r => r.Ratings);
}

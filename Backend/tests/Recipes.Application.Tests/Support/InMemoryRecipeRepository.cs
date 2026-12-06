using Recipes.Application.Common;
using Recipes.Domain.Entities;
using Recipes.Domain.Primitives;
using Recipes.Domain.Repositories;

namespace Recipes.Application.Tests.Support;

/// <summary>Hand-written fake for handler tests: a list of recipes behind the repository interfaces.</summary>
public sealed class InMemoryRecipeRepository : IRecipeRepository, IRecipeChildIdLookup
{
    private readonly List<Recipe> _recipes = [];

    public int SaveCount { get; private set; }

    public IReadOnlyList<Recipe> Recipes => _recipes;

    public InMemoryRecipeRepository(params Recipe[] recipes) => _recipes.AddRange(recipes);

    public Task<Recipe?> GetByIdAsync(RecipeId id, CancellationToken cancellationToken = default)
        => Task.FromResult(_recipes.SingleOrDefault(r => r.Id == id));

    public Task<IReadOnlyList<Recipe>> GetAllAsync(CancellationToken cancellationToken = default)
        => Task.FromResult<IReadOnlyList<Recipe>>(_recipes);

    public Task<IReadOnlyList<Recipe>> GetByHouseholdIdsAsync(
        IReadOnlyList<HouseholdId> householdIds, CancellationToken cancellationToken = default)
        => Task.FromResult<IReadOnlyList<Recipe>>(_recipes);

    public Task<IReadOnlyList<Recipe>> SearchByIngredientNameAsync(
        string ingredientName, CancellationToken cancellationToken = default)
        => Task.FromResult<IReadOnlyList<Recipe>>([]);

    public void Add(Recipe recipe) => _recipes.Add(recipe);

    public void Remove(Recipe recipe) => _recipes.Remove(recipe);

    public void RemoveRange(IEnumerable<Recipe> recipes) => _recipes.RemoveAll(recipes.Contains);

    public Task SaveChangesAsync(CancellationToken cancellationToken = default)
    {
        SaveCount++;
        return Task.CompletedTask;
    }

    public Task<bool> IngredientIdUsedByOtherRecipeAsync(
        RecipeIngredientId id, RecipeId recipeId, CancellationToken cancellationToken = default)
        => Task.FromResult(_recipes.Any(r => r.Id != recipeId && r.Ingredients.Any(i => i.Id == id)));

    public Task<bool> StepIdUsedByOtherRecipeAsync(
        RecipeStepId id, RecipeId recipeId, CancellationToken cancellationToken = default)
        => Task.FromResult(_recipes.Any(r => r.Id != recipeId && r.Steps.Any(s => s.Id == id)));
}

public sealed class StubCurrentUser(params HouseholdId[] households) : ICurrentUser
{
    public UserId UserId { get; } = UserId.New();

    public Task<IReadOnlyList<HouseholdId>> GetHouseholdIdsAsync(CancellationToken ct)
        => Task.FromResult<IReadOnlyList<HouseholdId>>(households);

    public void InvalidateHouseholdCache() { }
}

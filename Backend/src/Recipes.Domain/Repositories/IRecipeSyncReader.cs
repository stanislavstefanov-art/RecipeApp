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

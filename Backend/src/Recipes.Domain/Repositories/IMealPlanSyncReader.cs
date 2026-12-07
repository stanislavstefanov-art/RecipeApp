using Recipes.Domain.Entities;
using Recipes.Domain.Primitives;

namespace Recipes.Domain.Repositories;

/// <summary>Read side used by the mobile sync. Results are untracked.</summary>
public interface IMealPlanSyncReader
{
    /// <summary>Id and household of every meal plan; scoping is applied by the caller.</summary>
    Task<IReadOnlyList<MealPlanSyncIndexEntry>> GetSyncIndexAsync(CancellationToken cancellationToken = default);

    /// <summary>Plans changed after <paramref name="changedSince"/> (all when null), with entries and assignments.</summary>
    Task<IReadOnlyList<MealPlan>> GetChangedWithEntriesAsync(DateTimeOffset? changedSince, CancellationToken cancellationToken = default);

    /// <summary>The given plans with entries and assignments.</summary>
    Task<IReadOnlyList<MealPlan>> GetByIdsWithEntriesAsync(IReadOnlyCollection<MealPlanId> ids, CancellationToken cancellationToken = default);

    /// <summary>Names for the recipes and persons the given plans refer to (missing ones are simply absent).</summary>
    Task<MealPlanNames> GetNamesAsync(
        IReadOnlyCollection<RecipeId> recipeIds,
        IReadOnlyCollection<PersonId> personIds,
        CancellationToken cancellationToken = default);
}

public sealed record MealPlanSyncIndexEntry(MealPlanId Id, HouseholdId HouseholdId);

public sealed record MealPlanNames(
    IReadOnlyDictionary<RecipeId, string> Recipes,
    IReadOnlyDictionary<PersonId, string> Persons);

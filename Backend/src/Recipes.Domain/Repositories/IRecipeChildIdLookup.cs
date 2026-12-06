using Recipes.Domain.Primitives;

namespace Recipes.Domain.Repositories;

/// <summary>
/// Detects client-supplied ingredient/step ids that already belong to a different recipe, so the API can answer
/// 409 instead of failing on the primary-key constraint.
/// </summary>
public interface IRecipeChildIdLookup
{
    Task<bool> IngredientIdUsedByOtherRecipeAsync(
        RecipeIngredientId id, RecipeId recipeId, CancellationToken cancellationToken = default);

    Task<bool> StepIdUsedByOtherRecipeAsync(
        RecipeStepId id, RecipeId recipeId, CancellationToken cancellationToken = default);
}

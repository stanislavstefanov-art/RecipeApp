using ErrorOr;
using MediatR;

namespace Recipes.Application.Recipes.UpdateIngredientInRecipe;

/// <param name="ExpectedName">With <paramref name="ExpectedQuantity"/>: the values the client saw. Both must be sent.</param>
public sealed record UpdateIngredientInRecipeCommand(
    Guid RecipeId,
    Guid IngredientId,
    string Name,
    decimal Quantity,
    string Unit,
    string? ExpectedName = null,
    decimal? ExpectedQuantity = null,
    string? ExpectedUnit = null) : IRequest<ErrorOr<Success>>;

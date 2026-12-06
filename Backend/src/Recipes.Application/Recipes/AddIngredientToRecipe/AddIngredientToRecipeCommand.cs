using ErrorOr;
using MediatR;

namespace Recipes.Application.Recipes.AddIngredientToRecipe;

/// <param name="Id">Optional client-supplied ingredient id; re-sending the same id is a no-op.</param>
public sealed record AddIngredientToRecipeCommand(
    Guid RecipeId,
    string Name,
    decimal Quantity,
    string Unit,
    Guid? Id = null) : IRequest<ErrorOr<Success>>;

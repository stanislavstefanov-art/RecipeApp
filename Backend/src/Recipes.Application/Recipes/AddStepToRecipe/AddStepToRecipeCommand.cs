using ErrorOr;
using MediatR;

namespace Recipes.Application.Recipes.AddStepToRecipe;

/// <param name="Id">Optional client-supplied step id; re-sending the same id is a no-op.</param>
public sealed record AddStepToRecipeCommand(
    Guid RecipeId,
    string Instruction,
    Guid? Id = null) : IRequest<ErrorOr<Success>>;

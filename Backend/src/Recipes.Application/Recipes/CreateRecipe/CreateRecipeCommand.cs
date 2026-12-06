using ErrorOr;
using MediatR;

namespace Recipes.Application.Recipes.CreateRecipe;

/// <param name="Id">Optional client-supplied id (offline-created recipes); a retry with the same id is safe.</param>
public sealed record CreateRecipeCommand(string Name, Guid HouseholdId, int RecipeType = 1, bool IsImported = false, int? DifficultyLevel = null, int Origin = 1, Guid? Id = null) : IRequest<ErrorOr<CreateRecipeResponse>>;

public sealed record CreateRecipeResponse(Guid Id);

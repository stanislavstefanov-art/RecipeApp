using ErrorOr;
using MediatR;

namespace Recipes.Application.Recipes.UpdateRecipe;

/// <param name="ExpectedName">The name the client saw; when sent, a different current name is a 409.</param>
public sealed record UpdateRecipeCommand(Guid Id, string Name, string? ExpectedName = null) : IRequest<ErrorOr<Updated>>;

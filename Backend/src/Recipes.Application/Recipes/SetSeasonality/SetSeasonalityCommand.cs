using ErrorOr;
using MediatR;

namespace Recipes.Application.Recipes.SetSeasonality;

public sealed record SetSeasonalityCommand(Guid RecipeId, int Seasonality, int? ExpectedValue = null)
    : IRequest<ErrorOr<Success>>;

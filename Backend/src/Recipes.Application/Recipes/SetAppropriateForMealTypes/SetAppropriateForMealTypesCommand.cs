using ErrorOr;
using MediatR;

namespace Recipes.Application.Recipes.SetAppropriateForMealTypes;

public sealed record SetAppropriateForMealTypesCommand(
    Guid RecipeId,
    IReadOnlyList<int> MealTypes,
    IReadOnlyList<int>? ExpectedMealTypes = null) : IRequest<ErrorOr<Success>>;

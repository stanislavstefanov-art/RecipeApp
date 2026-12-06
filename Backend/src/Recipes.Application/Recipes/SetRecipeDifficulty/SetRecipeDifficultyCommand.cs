using ErrorOr;
using MediatR;

namespace Recipes.Application.Recipes.SetRecipeDifficulty;

/// <param name="HasExpectedDifficulty">True when the client sent the value it saw (which may itself be null = unset).</param>
public sealed record SetRecipeDifficultyCommand(
    Guid RecipeId,
    int? DifficultyLevel,
    int? ExpectedDifficultyLevel = null,
    bool HasExpectedDifficulty = false) : IRequest<ErrorOr<Success>>;

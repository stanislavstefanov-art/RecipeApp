using ErrorOr;
using MediatR;
using Recipes.Application.Recipes.GetRecipe;

namespace Recipes.Application.Recipes.SyncRecipes;

/// <summary>
/// Mobile sync pull. No parameters → all visible recipes; <see cref="ChangedSince"/> only → those changed after it;
/// <see cref="Ids"/> only → just those; both → union.
/// </summary>
public sealed record SyncRecipesQuery(DateTimeOffset? ChangedSince, IReadOnlyList<Guid>? Ids)
    : IRequest<ErrorOr<RecipeSyncDto>>;

public sealed record RecipeSyncDto(
    DateTimeOffset ServerTime,
    IReadOnlyList<RecipeDto> Items,
    IReadOnlyList<Guid> LiveIds);

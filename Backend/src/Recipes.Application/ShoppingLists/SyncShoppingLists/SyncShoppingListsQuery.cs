using ErrorOr;
using MediatR;
using Recipes.Application.ShoppingLists.GetShoppingList;

namespace Recipes.Application.ShoppingLists.SyncShoppingLists;

/// <summary>
/// Mobile sync pull. No parameters → all visible lists; <see cref="ChangedSince"/> only → those changed after it;
/// <see cref="Ids"/> only → just those; both → union. Deleted lists are detected from <c>LiveIds</c>.
/// </summary>
public sealed record SyncShoppingListsQuery(DateTimeOffset? ChangedSince, IReadOnlyList<Guid>? Ids)
    : IRequest<ErrorOr<ShoppingListSyncDto>>;

public sealed record ShoppingListSyncDto(
    DateTimeOffset ServerTime,
    IReadOnlyList<ShoppingListSyncItemDto> Items,
    IReadOnlyList<Guid> LiveIds);

public sealed record ShoppingListSyncItemDto(
    Guid Id,
    string Name,
    Guid? HouseholdId,
    DateTimeOffset UpdatedAt,
    IReadOnlyList<ShoppingListDetailsItemDto> Items);

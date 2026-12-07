using ErrorOr;
using MediatR;
using Recipes.Application.Common;
using Recipes.Application.ShoppingLists.GetShoppingList;
using Recipes.Domain.Entities;
using Recipes.Domain.Primitives;
using Recipes.Domain.Repositories;

namespace Recipes.Application.ShoppingLists.SyncShoppingLists;

public sealed class SyncShoppingListsHandler : IRequestHandler<SyncShoppingListsQuery, ErrorOr<ShoppingListSyncDto>>
{
    private readonly IShoppingListSyncReader _reader;
    private readonly ICurrentUser _currentUser;
    private readonly TimeProvider _time;

    public SyncShoppingListsHandler(IShoppingListSyncReader reader, ICurrentUser currentUser, TimeProvider time)
    {
        _reader = reader;
        _currentUser = currentUser;
        _time = time;
    }

    public async Task<ErrorOr<ShoppingListSyncDto>> Handle(SyncShoppingListsQuery request, CancellationToken cancellationToken)
    {
        // Captured before reading: a change committed while we read is picked up next time, never lost.
        var serverTime = _time.GetUtcNow();

        var householdIds = (await _currentUser.GetHouseholdIdsAsync(cancellationToken)).ToHashSet();
        var index = await _reader.GetSyncIndexAsync(cancellationToken);
        var visible = index
            .Where(e => e.HouseholdId.HasValue && householdIds.Contains(e.HouseholdId.Value))
            .Select(e => e.Id)
            .ToHashSet();

        var requestedIds = (request.Ids ?? [])
            .Select(ShoppingListId.From)
            .Where(visible.Contains)
            .ToList();

        var onlyIds = request.ChangedSince is null && request.Ids is { Count: > 0 };
        IReadOnlyList<ShoppingList> changed = onlyIds
            ? []
            : await _reader.GetChangedWithItemsAsync(request.ChangedSince, cancellationToken);
        var byId = await _reader.GetByIdsWithItemsAsync(requestedIds, cancellationToken);

        var items = changed
            .Concat(byId)
            .Where(l => visible.Contains(l.Id))
            .DistinctBy(l => l.Id)
            .OrderBy(l => l.Name)
            .Select(ToDto)
            .ToList();

        return new ShoppingListSyncDto(serverTime, items, visible.Select(id => id.Value).ToList());
    }

    private static ShoppingListSyncItemDto ToDto(ShoppingList list) => new(
        list.Id.Value,
        list.Name,
        list.HouseholdId?.Value,
        list.UpdatedAt,
        list.Items
            .Select(i => new ShoppingListDetailsItemDto(
                i.Id.Value,
                i.ProductId.Value,
                i.ProductName,
                i.Quantity,
                i.Unit,
                i.IsPurchased,
                i.Notes,
                (int)i.SourceType,
                i.SourceReferenceId,
                i.RecipeSources
                    .Select(s => new ShoppingListItemRecipeSourceDto(s.RecipeId.Value, s.RecipeName, s.Portions))
                    .ToList()))
            .ToList());
}

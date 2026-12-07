using Recipes.Domain.Entities;
using Recipes.Domain.Primitives;

namespace Recipes.Domain.Repositories;

/// <summary>Read side used by the mobile sync. Results are untracked.</summary>
public interface IShoppingListSyncReader
{
    /// <summary>Id and household of every shopping list; scoping is applied by the caller.</summary>
    Task<IReadOnlyList<ShoppingListSyncIndexEntry>> GetSyncIndexAsync(CancellationToken cancellationToken = default);

    /// <summary>Lists changed after <paramref name="changedSince"/> (all when null), with their items.</summary>
    Task<IReadOnlyList<ShoppingList>> GetChangedWithItemsAsync(DateTimeOffset? changedSince, CancellationToken cancellationToken = default);

    /// <summary>The given lists with their items.</summary>
    Task<IReadOnlyList<ShoppingList>> GetByIdsWithItemsAsync(IReadOnlyCollection<ShoppingListId> ids, CancellationToken cancellationToken = default);

    /// <summary>True when the item id already belongs to a different list (a client-generated id collision).</summary>
    Task<bool> ItemIdUsedByOtherListAsync(ShoppingListItemId id, ShoppingListId listId, CancellationToken cancellationToken = default);

    /// <summary>True when a list with this id exists, and its household (null when it has none).</summary>
    Task<ShoppingListSyncIndexEntry?> FindAsync(ShoppingListId id, CancellationToken cancellationToken = default);
}

public sealed record ShoppingListSyncIndexEntry(ShoppingListId Id, HouseholdId? HouseholdId);

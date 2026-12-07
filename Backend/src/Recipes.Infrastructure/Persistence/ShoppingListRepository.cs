using Microsoft.EntityFrameworkCore;
using Recipes.Domain.Entities;
using Recipes.Domain.Primitives;
using Recipes.Domain.Repositories;

namespace Recipes.Infrastructure.Persistence;

public sealed class ShoppingListRepository : IShoppingListRepository, IShoppingListSyncReader
{
    private readonly RecipesDbContext _dbContext;

    public ShoppingListRepository(RecipesDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public async Task<ShoppingList?> GetByIdAsync(ShoppingListId id, CancellationToken cancellationToken = default)
    {
        return await _dbContext.ShoppingLists
            .Include(x => x.Items)
                .ThenInclude(x => x.RecipeSources)
            .SingleOrDefaultAsync(x => x.Id == id, cancellationToken);
    }

    public async Task AddAsync(ShoppingList shoppingList, CancellationToken cancellationToken = default)
    {
        await _dbContext.ShoppingLists.AddAsync(shoppingList, cancellationToken);
    }

    public async Task<IReadOnlyList<ShoppingList>> GetAllAsync(CancellationToken cancellationToken = default)
    {
        return await _dbContext.ShoppingLists
            .Include(x => x.Items)
            .OrderBy(x => x.Name)
            .ToListAsync(cancellationToken);
    }

    public async Task<IReadOnlyList<ShoppingList>> GetByHouseholdIdsAsync(
        IReadOnlyList<HouseholdId> householdIds,
        CancellationToken cancellationToken = default)
    {
        // EF Core can't translate any operation against a nullable strongly-typed
        // ID with a value conversion — filter client-side. Volumes are small.
        var ids = householdIds.Select(h => h.Value).ToHashSet();
        var all = await _dbContext.ShoppingLists
            .Include(x => x.Items)
            .ToListAsync(cancellationToken);
        return all
            .Where(x => x.HouseholdId.HasValue && ids.Contains(x.HouseholdId.Value.Value))
            .OrderBy(x => x.Name)
            .ToList();
    }

    public void Remove(ShoppingList shoppingList) => _dbContext.ShoppingLists.Remove(shoppingList);

    public void RemoveRange(IEnumerable<ShoppingList> shoppingLists) => _dbContext.ShoppingLists.RemoveRange(shoppingLists);

    public Task SaveChangesAsync(CancellationToken cancellationToken = default)
    {
        return _dbContext.SaveChangesAsync(cancellationToken);
    }

    public async Task<IReadOnlyList<ShoppingListSyncIndexEntry>> GetSyncIndexAsync(CancellationToken cancellationToken = default)
    {
        var rows = await _dbContext.ShoppingLists
            .AsNoTracking()
            .Select(l => new { l.Id, l.HouseholdId })
            .ToListAsync(cancellationToken);
        return rows.Select(l => new ShoppingListSyncIndexEntry(l.Id, l.HouseholdId)).ToList();
    }

    public async Task<IReadOnlyList<ShoppingList>> GetChangedWithItemsAsync(
        DateTimeOffset? changedSince,
        CancellationToken cancellationToken = default)
    {
        var query = WithItems();
        if (changedSince is { } since)
        {
            query = query.Where(l => l.UpdatedAt > since);
        }
        return await query.ToListAsync(cancellationToken);
    }

    public async Task<IReadOnlyList<ShoppingList>> GetByIdsWithItemsAsync(
        IReadOnlyCollection<ShoppingListId> ids,
        CancellationToken cancellationToken = default)
    {
        if (ids.Count == 0)
        {
            return [];
        }
        var idList = ids.ToList();
        return await WithItems().Where(l => idList.Contains(l.Id)).ToListAsync(cancellationToken);
    }

    public Task<bool> ItemIdUsedByOtherListAsync(
        ShoppingListItemId id, ShoppingListId listId, CancellationToken cancellationToken = default)
        => _dbContext.Set<ShoppingListItem>().AsNoTracking().AnyAsync(i => i.Id == id && i.ShoppingListId != listId, cancellationToken);

    public async Task<ShoppingListSyncIndexEntry?> FindAsync(ShoppingListId id, CancellationToken cancellationToken = default)
    {
        var row = await _dbContext.ShoppingLists
            .AsNoTracking()
            .Where(l => l.Id == id)
            .Select(l => new { l.Id, l.HouseholdId })
            .SingleOrDefaultAsync(cancellationToken);
        return row is null ? null : new ShoppingListSyncIndexEntry(row.Id, row.HouseholdId);
    }

    private IQueryable<ShoppingList> WithItems() => _dbContext.ShoppingLists
        .AsNoTracking()
        .AsSplitQuery()
        .Include(l => l.Items)
            .ThenInclude(i => i.RecipeSources);
}

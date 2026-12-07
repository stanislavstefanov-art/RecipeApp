using Microsoft.EntityFrameworkCore;
using Recipes.Domain.Entities;
using Recipes.Domain.Primitives;
using Recipes.Domain.Repositories;

namespace Recipes.Infrastructure.Persistence;

public sealed class ExpenseSyncReader : IExpenseSyncReader
{
    private readonly RecipesDbContext _db;

    public ExpenseSyncReader(RecipesDbContext db)
    {
        _db = db;
    }

    public async Task<IReadOnlyList<ExpenseSyncIndexEntry>> GetIndexAsync(CancellationToken cancellationToken = default)
    {
        var rows = await _db.Expenses
            .AsNoTracking()
            .Select(e => new { e.Id, e.HouseholdId })
            .ToListAsync(cancellationToken);
        return rows.Select(e => new ExpenseSyncIndexEntry(e.Id, e.HouseholdId)).ToList();
    }

    public async Task<IReadOnlyList<Expense>> GetWithItemsAsync(
        DateTimeOffset? createdAfter,
        IReadOnlyCollection<ExpenseId>? ids,
        CancellationToken cancellationToken = default)
    {
        var query = _db.Expenses.AsNoTracking().AsSplitQuery().Include(e => e.Items).AsQueryable();

        var idList = ids?.ToList() ?? [];
        if (createdAfter is { } after && idList.Count > 0)
        {
            query = query.Where(e => e.CreatedAt > after || idList.Contains(e.Id));
        }
        else if (createdAfter is { } onlyAfter)
        {
            query = query.Where(e => e.CreatedAt > onlyAfter);
        }
        else if (idList.Count > 0)
        {
            query = query.Where(e => idList.Contains(e.Id));
        }

        return await query.OrderBy(e => e.ExpenseDate).ThenBy(e => e.CreatedAt).ToListAsync(cancellationToken);
    }
}

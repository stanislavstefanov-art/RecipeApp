using Recipes.Domain.Entities;
using Recipes.Domain.Primitives;

namespace Recipes.Domain.Repositories;

/// <summary>Read side used by the mobile sync. Results are untracked; household scoping is applied by the caller.</summary>
public interface IExpenseSyncReader
{
    /// <summary>Id and household of every expense — cheap; deletions are detected from this list.</summary>
    Task<IReadOnlyList<ExpenseSyncIndexEntry>> GetIndexAsync(CancellationToken cancellationToken = default);

    /// <summary>
    /// Expenses recorded after <paramref name="createdAfter"/> (all when null and no ids), plus the given ones, with their
    /// receipt items. Expenses are never edited, only created or deleted.
    /// </summary>
    Task<IReadOnlyList<Expense>> GetWithItemsAsync(
        DateTimeOffset? createdAfter,
        IReadOnlyCollection<ExpenseId>? ids,
        CancellationToken cancellationToken = default);
}

public sealed record ExpenseSyncIndexEntry(ExpenseId Id, HouseholdId? HouseholdId);

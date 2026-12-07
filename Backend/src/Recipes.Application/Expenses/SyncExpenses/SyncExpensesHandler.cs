using ErrorOr;
using MediatR;
using Recipes.Application.Common;
using Recipes.Domain.Primitives;
using Recipes.Domain.Repositories;

namespace Recipes.Application.Expenses.SyncExpenses;

public sealed class SyncExpensesHandler : IRequestHandler<SyncExpensesQuery, ErrorOr<ExpenseSyncDto>>
{
    private readonly IExpenseSyncReader _reader;
    private readonly ICurrentUser _currentUser;
    private readonly TimeProvider _time;

    public SyncExpensesHandler(IExpenseSyncReader reader, ICurrentUser currentUser, TimeProvider time)
    {
        _reader = reader;
        _currentUser = currentUser;
        _time = time;
    }

    public async Task<ErrorOr<ExpenseSyncDto>> Handle(SyncExpensesQuery request, CancellationToken cancellationToken)
    {
        // Captured before reading: an expense committed while we read is picked up next time, never lost.
        var serverTime = _time.GetUtcNow();

        var householdIds = (await _currentUser.GetHouseholdIdsAsync(cancellationToken)).ToHashSet();
        var index = await _reader.GetIndexAsync(cancellationToken);
        var visible = index
            .Where(e => e.HouseholdId.HasValue && householdIds.Contains(e.HouseholdId.Value))
            .Select(e => e.Id)
            .ToHashSet();

        var requested = (request.Ids ?? [])
            .Select(ExpenseId.From)
            .Where(visible.Contains)
            .ToList();

        // With only ids asked for there is no "changed since": return just those.
        var onlyIds = request.ChangedSince is null && request.Ids is { Count: > 0 };

        IReadOnlyList<Domain.Entities.Expense> rows;
        if (onlyIds && requested.Count == 0)
        {
            rows = [];
        }
        else
        {
            rows = await _reader.GetWithItemsAsync(
                onlyIds ? null : request.ChangedSince,
                requested.Count > 0 ? requested : null,
                cancellationToken);
        }

        var items = rows
            .Where(e => visible.Contains(e.Id))
            .DistinctBy(e => e.Id)
            .Select(e => new ExpenseSyncItemDto(
                e.Id.Value,
                e.HouseholdId?.Value,
                e.Amount,
                e.Currency,
                e.ExpenseDate,
                (int)e.Category,
                e.Description,
                (int)e.SourceType,
                e.SourceReferenceId,
                e.CreatedAt))
            .ToList();

        return new ExpenseSyncDto(serverTime, items, visible.Select(id => id.Value).ToList());
    }
}

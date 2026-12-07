using ErrorOr;
using MediatR;

namespace Recipes.Application.Expenses.SyncExpenses;

/// <summary>
/// Mobile sync pull of the household expenses the user can see. No parameters → everything; <see cref="ChangedSince"/> →
/// expenses recorded after it; <see cref="Ids"/> → just those; both → union. Expenses are never edited, so the time they
/// were recorded is the only change signal; deletions are detected from <c>LiveIds</c>.
/// </summary>
public sealed record SyncExpensesQuery(DateTimeOffset? ChangedSince, IReadOnlyList<Guid>? Ids)
    : IRequest<ErrorOr<ExpenseSyncDto>>;

public sealed record ExpenseSyncDto(
    DateTimeOffset ServerTime,
    IReadOnlyList<ExpenseSyncItemDto> Items,
    IReadOnlyList<Guid> LiveIds);

public sealed record ExpenseSyncItemDto(
    Guid Id,
    Guid? HouseholdId,
    decimal Amount,
    string Currency,
    DateOnly ExpenseDate,
    int Category,
    string Description,
    int SourceType,
    Guid? SourceReferenceId,
    DateTimeOffset CreatedAt);

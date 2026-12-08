using ErrorOr;
using MediatR;

namespace Recipes.Application.CookingLog.SyncCookingLog;

/// <summary>
/// Mobile sync pull of the signed-in user's cooking log. No parameters → everything; <see cref="ChangedSince"/> →
/// entries created after it; <see cref="Ids"/> → just those; both → union. Entries are never edited, so creation time is
/// the only change signal; deletions are detected from <c>LiveIds</c>.
/// </summary>
public sealed record SyncCookingLogQuery(DateTimeOffset? ChangedSince, IReadOnlyList<Guid>? Ids)
    : IRequest<ErrorOr<CookingLogSyncDto>>;

public sealed record CookingLogSyncDto(
    DateTimeOffset ServerTime,
    IReadOnlyList<CookingLogSyncEntryDto> Items,
    IReadOnlyList<Guid> LiveIds);

public sealed record CookingLogSyncEntryDto(
    Guid Id,
    Guid RecipeId,
    string RecipeName,
    DateOnly CookedOn,
    int Servings,
    string? Notes,
    DateTimeOffset CreatedAt,
    IReadOnlyList<Guid>? PreparedByPersonIds = null);

using ErrorOr;
using MediatR;
using Recipes.Application.Common;
using Recipes.Domain.Primitives;
using Recipes.Domain.Repositories;

namespace Recipes.Application.CookingLog.SyncCookingLog;

public sealed class SyncCookingLogHandler : IRequestHandler<SyncCookingLogQuery, ErrorOr<CookingLogSyncDto>>
{
    private readonly ICookingLogSyncReader _reader;
    private readonly ICurrentUser _currentUser;
    private readonly TimeProvider _time;

    public SyncCookingLogHandler(ICookingLogSyncReader reader, ICurrentUser currentUser, TimeProvider time)
    {
        _reader = reader;
        _currentUser = currentUser;
        _time = time;
    }

    public async Task<ErrorOr<CookingLogSyncDto>> Handle(SyncCookingLogQuery request, CancellationToken cancellationToken)
    {
        // Captured before reading: an entry committed while we read is picked up next time, never lost.
        var serverTime = _time.GetUtcNow();
        var userId = _currentUser.UserId;

        var liveIds = await _reader.GetIdsAsync(userId, cancellationToken);
        var live = liveIds.ToHashSet();

        var requested = (request.Ids ?? [])
            .Select(CookingLogEntryId.From)
            .Where(live.Contains)
            .ToList();

        // With only ids asked for there is no "changed since": return just those.
        var onlyIds = request.ChangedSince is null && request.Ids is { Count: > 0 };

        IReadOnlyList<CookingLogRow> rows;
        if (onlyIds && requested.Count == 0)
        {
            rows = [];
        }
        else
        {
            rows = await _reader.GetRowsAsync(
                userId,
                onlyIds ? null : request.ChangedSince,
                requested.Count > 0 ? requested : null,
                cancellationToken);
        }

        var items = rows
            .Select(r => new CookingLogSyncEntryDto(
                r.Entry.Id.Value,
                r.Entry.RecipeId.Value,
                r.RecipeName,
                r.Entry.CookedOn,
                r.Entry.Servings,
                r.Entry.Notes,
                r.Entry.CreatedAt,
                r.Entry.PreparedBy.Select(p => p.PersonId.Value).ToList()))
            .ToList();

        return new CookingLogSyncDto(serverTime, items, liveIds.Select(id => id.Value).ToList());
    }
}

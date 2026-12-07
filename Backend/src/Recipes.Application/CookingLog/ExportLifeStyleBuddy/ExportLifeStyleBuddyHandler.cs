using ErrorOr;
using MediatR;
using Recipes.Application.Common;
using Recipes.Domain.Repositories;

namespace Recipes.Application.CookingLog.ExportLifeStyleBuddy;

public sealed class ExportLifeStyleBuddyHandler
    : IRequestHandler<ExportLifeStyleBuddyQuery, ErrorOr<IReadOnlyList<LifeStyleBuddyEventDto>>>
{
    /// <summary>
    /// A cooking log entry has a date, not a time. The event gets a fixed instant, noon UTC, which is the same calendar
    /// day for anyone from UTC-11 to UTC+11 (midnight would fall on the previous day for half the world).
    /// </summary>
    public static readonly TimeOnly FixedTime = new(12, 0);

    private const string TimestampFormat = "yyyy-MM-dd'T'HH:mm:ss.fff'Z'";

    private readonly ICookingLogSyncReader _reader;
    private readonly ICurrentUser _currentUser;

    public ExportLifeStyleBuddyHandler(ICookingLogSyncReader reader, ICurrentUser currentUser)
    {
        _reader = reader;
        _currentUser = currentUser;
    }

    public async Task<ErrorOr<IReadOnlyList<LifeStyleBuddyEventDto>>> Handle(
        ExportLifeStyleBuddyQuery request, CancellationToken cancellationToken)
    {
        var rows = await _reader.GetRowsAsync(_currentUser.UserId, null, null, cancellationToken);

        IReadOnlyList<LifeStyleBuddyEventDto> events = rows
            .Where(r => request.From is null || r.Entry.CookedOn >= request.From)
            .Where(r => request.To is null || r.Entry.CookedOn <= request.To)
            .OrderBy(r => r.Entry.CookedOn)
            .ThenBy(r => r.Entry.CreatedAt)
            .Select(r => new LifeStyleBuddyEventDto(
                r.Entry.CookedOn.ToDateTime(FixedTime, DateTimeKind.Utc).ToString(TimestampFormat),
                "cooking",
                "INT", // cooking is skill-building, not a workout (the format's own guidance)
                // The format rejects a blank title for the whole file, so a deleted recipe still gets one.
                string.IsNullOrWhiteSpace(r.RecipeName) ? "Cooked a meal" : r.RecipeName,
                // Notes and who prepared it stay here: they are not exchange-format fields.
                new Dictionary<string, object> { ["servings"] = r.Entry.Servings }))
            .ToList();

        return ErrorOrFactory.From(events);
    }
}

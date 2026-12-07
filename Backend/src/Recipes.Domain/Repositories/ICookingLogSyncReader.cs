using Recipes.Domain.Entities;
using Recipes.Domain.Primitives;

namespace Recipes.Domain.Repositories;

/// <summary>Read side used by the mobile sync and the LifeStyleBuddy export. Results are untracked.</summary>
public interface ICookingLogSyncReader
{
    /// <summary>Ids of every entry the user has logged — cheap; deletions are detected from this list.</summary>
    Task<IReadOnlyList<CookingLogEntryId>> GetIdsAsync(UserId userId, CancellationToken cancellationToken = default);

    /// <summary>
    /// The user's entries with their recipe's name. [createdAfter] limits to entries created after it; [ids] adds
    /// those specific entries; both null returns everything. Entries are never edited, only created or deleted.
    /// </summary>
    Task<IReadOnlyList<CookingLogRow>> GetRowsAsync(
        UserId userId,
        DateTimeOffset? createdAfter,
        IReadOnlyCollection<CookingLogEntryId>? ids,
        CancellationToken cancellationToken = default);
}

public sealed record CookingLogRow(CookingLogEntry Entry, string RecipeName);

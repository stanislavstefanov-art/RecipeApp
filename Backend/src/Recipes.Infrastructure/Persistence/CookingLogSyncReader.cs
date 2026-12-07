using Microsoft.EntityFrameworkCore;
using Recipes.Domain.Entities;
using Recipes.Domain.Primitives;
using Recipes.Domain.Repositories;

namespace Recipes.Infrastructure.Persistence;

public sealed class CookingLogSyncReader : ICookingLogSyncReader
{
    private readonly RecipesDbContext _db;

    public CookingLogSyncReader(RecipesDbContext db)
    {
        _db = db;
    }

    public async Task<IReadOnlyList<CookingLogEntryId>> GetIdsAsync(UserId userId, CancellationToken cancellationToken = default)
        => await _db.CookingLogEntries
            .AsNoTracking()
            .Where(e => e.UserId == userId)
            .Select(e => e.Id)
            .ToListAsync(cancellationToken);

    public async Task<IReadOnlyList<CookingLogRow>> GetRowsAsync(
        UserId userId,
        DateTimeOffset? createdAfter,
        IReadOnlyCollection<CookingLogEntryId>? ids,
        CancellationToken cancellationToken = default)
    {
        var query = _db.CookingLogEntries.AsNoTracking().Where(e => e.UserId == userId);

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

        var entries = await query.OrderBy(e => e.CookedOn).ThenBy(e => e.CreatedAt).ToListAsync(cancellationToken);
        if (entries.Count == 0)
        {
            return [];
        }

        var recipeIds = entries.Select(e => e.RecipeId).Distinct().ToList();
        var names = (await _db.Recipes
                .AsNoTracking()
                .Where(r => recipeIds.Contains(r.Id))
                .Select(r => new { r.Id, r.Name })
                .ToListAsync(cancellationToken))
            .ToDictionary(r => r.Id, r => r.Name.Value);

        return entries.Select(e => new CookingLogRow(e, names.GetValueOrDefault(e.RecipeId, ""))).ToList();
    }
}

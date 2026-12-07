using Microsoft.EntityFrameworkCore;
using Recipes.Domain.Entities;
using Recipes.Domain.Primitives;
using Recipes.Domain.Repositories;

namespace Recipes.Infrastructure.Persistence;

public sealed class MealPlanSyncReader : IMealPlanSyncReader
{
    private readonly RecipesDbContext _db;

    public MealPlanSyncReader(RecipesDbContext db)
    {
        _db = db;
    }

    public async Task<IReadOnlyList<MealPlanSyncIndexEntry>> GetSyncIndexAsync(CancellationToken cancellationToken = default)
    {
        var rows = await _db.MealPlans
            .AsNoTracking()
            .Select(p => new { p.Id, p.HouseholdId })
            .ToListAsync(cancellationToken);
        return rows.Select(p => new MealPlanSyncIndexEntry(p.Id, p.HouseholdId)).ToList();
    }

    public async Task<IReadOnlyList<MealPlan>> GetChangedWithEntriesAsync(
        DateTimeOffset? changedSince, CancellationToken cancellationToken = default)
    {
        var query = WithEntries();
        if (changedSince is { } since)
        {
            query = query.Where(p => p.UpdatedAt > since);
        }
        return await query.ToListAsync(cancellationToken);
    }

    public async Task<IReadOnlyList<MealPlan>> GetByIdsWithEntriesAsync(
        IReadOnlyCollection<MealPlanId> ids, CancellationToken cancellationToken = default)
    {
        if (ids.Count == 0)
        {
            return [];
        }
        var idList = ids.ToList();
        return await WithEntries().Where(p => idList.Contains(p.Id)).ToListAsync(cancellationToken);
    }

    public async Task<MealPlanNames> GetNamesAsync(
        IReadOnlyCollection<RecipeId> recipeIds,
        IReadOnlyCollection<PersonId> personIds,
        CancellationToken cancellationToken = default)
    {
        var recipeList = recipeIds.ToList();
        var personList = personIds.ToList();

        var recipes = recipeList.Count == 0
            ? new Dictionary<RecipeId, string>()
            : (await _db.Recipes.AsNoTracking()
                    .Where(r => recipeList.Contains(r.Id))
                    .Select(r => new { r.Id, r.Name })
                    .ToListAsync(cancellationToken))
                .ToDictionary(r => r.Id, r => r.Name.Value);

        var persons = personList.Count == 0
            ? new Dictionary<PersonId, string>()
            : (await _db.Persons.AsNoTracking()
                    .Where(p => personList.Contains(p.Id))
                    .Select(p => new { p.Id, p.Name })
                    .ToListAsync(cancellationToken))
                .ToDictionary(p => p.Id, p => p.Name);

        return new MealPlanNames(recipes, persons);
    }

    private IQueryable<MealPlan> WithEntries() => _db.MealPlans
        .AsNoTracking()
        .AsSplitQuery()
        .Include(p => p.Entries)
            .ThenInclude(e => e.PersonAssignments);
}

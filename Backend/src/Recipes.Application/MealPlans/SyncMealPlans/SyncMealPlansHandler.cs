using ErrorOr;
using MediatR;
using Recipes.Application.Common;
using Recipes.Domain.Entities;
using Recipes.Domain.Primitives;
using Recipes.Domain.Repositories;

namespace Recipes.Application.MealPlans.SyncMealPlans;

public sealed class SyncMealPlansHandler : IRequestHandler<SyncMealPlansQuery, ErrorOr<MealPlanSyncDto>>
{
    private readonly IMealPlanSyncReader _reader;
    private readonly ICurrentUser _currentUser;
    private readonly TimeProvider _time;

    public SyncMealPlansHandler(IMealPlanSyncReader reader, ICurrentUser currentUser, TimeProvider time)
    {
        _reader = reader;
        _currentUser = currentUser;
        _time = time;
    }

    public async Task<ErrorOr<MealPlanSyncDto>> Handle(SyncMealPlansQuery request, CancellationToken cancellationToken)
    {
        // Captured before reading: a change committed while we read is picked up next time, never lost.
        var serverTime = _time.GetUtcNow();

        var householdIds = (await _currentUser.GetHouseholdIdsAsync(cancellationToken)).ToHashSet();
        var index = await _reader.GetSyncIndexAsync(cancellationToken);
        var visible = index
            .Where(e => householdIds.Contains(e.HouseholdId))
            .Select(e => e.Id)
            .ToHashSet();

        var requestedIds = (request.Ids ?? [])
            .Select(MealPlanId.From)
            .Where(visible.Contains)
            .ToList();

        var onlyIds = request.ChangedSince is null && request.Ids is { Count: > 0 };
        IReadOnlyList<MealPlan> changed = onlyIds
            ? []
            : await _reader.GetChangedWithEntriesAsync(request.ChangedSince, cancellationToken);
        var byId = await _reader.GetByIdsWithEntriesAsync(requestedIds, cancellationToken);

        var plans = changed
            .Concat(byId)
            .Where(p => visible.Contains(p.Id))
            .DistinctBy(p => p.Id)
            .OrderBy(p => p.Name)
            .ToList();

        var recipeIds = plans
            .SelectMany(p => p.Entries)
            .SelectMany(e => new[] { e.BaseRecipeId }
                .Concat(e.SaladRecipeId is { } salad ? [salad] : [])
                .Concat(e.PersonAssignments.Select(a => a.AssignedRecipeId)))
            .Distinct()
            .ToList();
        var personIds = plans
            .SelectMany(p => p.Entries)
            .SelectMany(e => e.PersonAssignments.Select(a => a.PersonId))
            .Distinct()
            .ToList();
        var names = await _reader.GetNamesAsync(recipeIds, personIds, cancellationToken);

        var items = plans.Select(p => new MealPlanSyncItemDto(
            p.Id.Value,
            p.Name,
            p.HouseholdId.Value,
            p.UpdatedAt,
            p.Entries
                .OrderBy(e => e.PlannedDate)
                .ThenBy(e => e.MealType)
                .Select(e => new MealPlanSyncEntryDto(
                    e.Id.Value,
                    e.BaseRecipeId.Value,
                    names.Recipes.GetValueOrDefault(e.BaseRecipeId, ""),
                    e.SaladRecipeId?.Value,
                    e.SaladRecipeId is { } saladId ? names.Recipes.GetValueOrDefault(saladId, "") : null,
                    e.PlannedDate,
                    (int)e.MealType,
                    (int)e.Scope,
                    e.PersonAssignments
                        .Select(a => new MealPlanSyncAssignmentDto(
                            a.PersonId.Value,
                            names.Persons.GetValueOrDefault(a.PersonId, ""),
                            a.PortionMultiplier,
                            a.AssignedRecipeId.Value,
                            names.Recipes.GetValueOrDefault(a.AssignedRecipeId, ""),
                            a.RecipeVariationId?.Value,
                            a.Notes))
                        .OrderBy(a => a.PersonName)
                        .ToList()))
                .ToList()))
            .ToList();

        return new MealPlanSyncDto(serverTime, items, visible.Select(id => id.Value).ToList());
    }
}

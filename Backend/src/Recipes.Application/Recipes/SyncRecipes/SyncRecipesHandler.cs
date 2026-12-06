using ErrorOr;
using MediatR;
using Recipes.Application.Common;
using Recipes.Domain.Entities;
using Recipes.Domain.Primitives;
using Recipes.Domain.Repositories;

namespace Recipes.Application.Recipes.SyncRecipes;

public sealed class SyncRecipesHandler : IRequestHandler<SyncRecipesQuery, ErrorOr<RecipeSyncDto>>
{
    private readonly IRecipeSyncReader _reader;
    private readonly ICurrentUser _currentUser;
    private readonly TimeProvider _time;

    public SyncRecipesHandler(IRecipeSyncReader reader, ICurrentUser currentUser, TimeProvider time)
    {
        _reader = reader;
        _currentUser = currentUser;
        _time = time;
    }

    public async Task<ErrorOr<RecipeSyncDto>> Handle(SyncRecipesQuery request, CancellationToken cancellationToken)
    {
        // Captured before reading: a change committed while we read is picked up next time, never lost.
        var serverTime = _time.GetUtcNow();

        var householdIds = (await _currentUser.GetHouseholdIdsAsync(cancellationToken)).ToHashSet();
        var index = await _reader.GetSyncIndexAsync(cancellationToken);
        var visible = index
            .Where(e => e.HouseholdId.HasValue && householdIds.Contains(e.HouseholdId.Value))
            .Select(e => e.Id)
            .ToHashSet();

        var requestedIds = (request.Ids ?? [])
            .Select(RecipeId.From)
            .Where(visible.Contains)
            .ToList();

        var onlyIds = request.ChangedSince is null && request.Ids is { Count: > 0 };
        IReadOnlyList<Recipe> changed = onlyIds
            ? []
            : await _reader.GetChangedWithDetailsAsync(request.ChangedSince, cancellationToken);
        var byId = await _reader.GetByIdsWithDetailsAsync(requestedIds, cancellationToken);

        var items = changed
            .Concat(byId)
            .Where(r => visible.Contains(r.Id))
            .DistinctBy(r => r.Id)
            .OrderBy(r => r.Name.Value)
            .Select(r => RecipeDtoMapper.ToDto(r, _currentUser.UserId))
            .ToList();

        return new RecipeSyncDto(serverTime, items, visible.Select(id => id.Value).ToList());
    }
}

using ErrorOr;
using MediatR;
using Recipes.Application.Common;
using Recipes.Domain.Entities;
using Recipes.Domain.Primitives;
using Recipes.Domain.Repositories;

namespace Recipes.Application.CookingLog.LogCookingEntry;

public sealed class LogCookingEntryCommandHandler : IRequestHandler<LogCookingEntryCommand, ErrorOr<CookingLogEntryDto>>
{
    private readonly IRecipeRepository _recipes;
    private readonly ICookingLogRepository _cookingLog;
    private readonly IPersonRepository _persons;
    private readonly ICurrentUser _currentUser;

    public LogCookingEntryCommandHandler(
        IRecipeRepository recipes,
        ICookingLogRepository cookingLog,
        IPersonRepository persons,
        ICurrentUser currentUser)
    {
        _recipes = recipes;
        _cookingLog = cookingLog;
        _persons = persons;
        _currentUser = currentUser;
    }

    public async Task<ErrorOr<CookingLogEntryDto>> Handle(
        LogCookingEntryCommand request, CancellationToken cancellationToken)
    {
        var recipeId = RecipeId.From(request.RecipeId);
        var recipe = await _recipes.GetByIdAsync(recipeId, cancellationToken);

        if (recipe is null)
            return Error.NotFound("Recipe.NotFound", $"Recipe '{request.RecipeId}' was not found.");

        if (recipe.HouseholdId.HasValue)
        {
            var memberIds = await _currentUser.GetHouseholdIdsAsync(cancellationToken);
            if (!memberIds.Contains(recipe.HouseholdId.Value))
                return Error.NotFound("Recipe.NotFound", $"Recipe '{request.RecipeId}' was not found.");
        }

        CookingLogEntryId? clientId = request.Id is { } raw ? CookingLogEntryId.From(raw) : null;
        if (clientId is { } id)
        {
            var existing = await _cookingLog.GetByIdAsync(id, cancellationToken);
            if (existing is not null)
            {
                // The same offline request arriving twice is fine; someone else's entry with this id is not.
                if (existing.UserId != _currentUser.UserId || existing.RecipeId != recipeId)
                    return Error.Conflict("CookingLogEntry.IdInUse", "A cooking log entry with this id already exists.");

                return new CookingLogEntryDto(
                    existing.Id.Value,
                    existing.RecipeId.Value,
                    recipe.Name.Value,
                    existing.CookedOn,
                    existing.Servings,
                    existing.Notes,
                    existing.CreatedAt,
                    await BuildPreparerDtosAsync(existing.PreparedBy.Select(p => p.PersonId).ToList(), cancellationToken));
            }
        }

        var preparerIds = request.PreparedByPersonIds?
            .Select(id => PersonId.From(id))
            .ToList() ?? [];

        var entry = new CookingLogEntry(
            recipeId,
            _currentUser.UserId,
            recipe.HouseholdId,
            request.CookedOn,
            request.Servings,
            request.Notes,
            DateTimeOffset.UtcNow,
            preparerIds,
            clientId);

        _cookingLog.Add(entry);
        await _cookingLog.SaveChangesAsync(cancellationToken);

        var preparerDtos = await BuildPreparerDtosAsync(preparerIds, cancellationToken);

        return new CookingLogEntryDto(
            entry.Id.Value,
            entry.RecipeId.Value,
            recipe.Name.Value,
            entry.CookedOn,
            entry.Servings,
            entry.Notes,
            entry.CreatedAt,
            preparerDtos);
    }

    private async Task<IReadOnlyList<CookingLogPreparerDto>> BuildPreparerDtosAsync(
        IReadOnlyList<PersonId> preparerIds, CancellationToken ct)
    {
        if (preparerIds.Count == 0) return [];

        var persons = await _persons.GetByIdsAsync(preparerIds, ct);
        var lookup = persons.ToDictionary(p => p.Id);

        return preparerIds
            .Where(id => lookup.ContainsKey(id))
            .Select(id => new CookingLogPreparerDto(id.Value, lookup[id].Name))
            .ToList();
    }
}

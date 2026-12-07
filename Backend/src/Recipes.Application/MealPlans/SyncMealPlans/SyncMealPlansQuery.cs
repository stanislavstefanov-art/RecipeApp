using ErrorOr;
using MediatR;

namespace Recipes.Application.MealPlans.SyncMealPlans;

/// <summary>
/// Mobile sync pull. No parameters → all visible meal plans; <see cref="ChangedSince"/> only → those changed after it;
/// <see cref="Ids"/> only → just those; both → union. Deleted plans are detected from <c>LiveIds</c>.
/// </summary>
public sealed record SyncMealPlansQuery(DateTimeOffset? ChangedSince, IReadOnlyList<Guid>? Ids)
    : IRequest<ErrorOr<MealPlanSyncDto>>;

public sealed record MealPlanSyncDto(
    DateTimeOffset ServerTime,
    IReadOnlyList<MealPlanSyncItemDto> Items,
    IReadOnlyList<Guid> LiveIds);

public sealed record MealPlanSyncItemDto(
    Guid Id,
    string Name,
    Guid HouseholdId,
    DateTimeOffset UpdatedAt,
    IReadOnlyList<MealPlanSyncEntryDto> Entries);

public sealed record MealPlanSyncEntryDto(
    Guid Id,
    Guid RecipeId,
    string RecipeName,
    Guid? SaladRecipeId,
    string? SaladRecipeName,
    DateOnly PlannedDate,
    int MealType,
    int Scope,
    IReadOnlyList<MealPlanSyncAssignmentDto> Assignments);

public sealed record MealPlanSyncAssignmentDto(
    Guid PersonId,
    string PersonName,
    decimal PortionMultiplier,
    Guid AssignedRecipeId = default,
    string AssignedRecipeName = "",
    Guid? RecipeVariationId = null,
    string? Notes = null);

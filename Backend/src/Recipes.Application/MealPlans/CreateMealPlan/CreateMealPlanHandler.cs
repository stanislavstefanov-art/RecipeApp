using ErrorOr;
using MediatR;
using Recipes.Application.Common;
using Recipes.Domain.Entities;
using Recipes.Domain.Primitives;
using Recipes.Domain.Repositories;

namespace Recipes.Application.MealPlans.CreateMealPlan;

public sealed class CreateMealPlanHandler
    : IRequestHandler<CreateMealPlanCommand, ErrorOr<CreateMealPlanResponse>>
{
    private readonly IMealPlanRepository _mealPlanRepository;
    private readonly IHouseholdRepository _householdRepository;
    private readonly ICurrentUser _currentUser;

    public CreateMealPlanHandler(
        IMealPlanRepository mealPlanRepository,
        IHouseholdRepository householdRepository,
        ICurrentUser currentUser)
    {
        _mealPlanRepository = mealPlanRepository;
        _householdRepository = householdRepository;
        _currentUser = currentUser;
    }

    public async Task<ErrorOr<CreateMealPlanResponse>> Handle(
        CreateMealPlanCommand request,
        CancellationToken cancellationToken)
    {
        var household = await _householdRepository.GetByIdAsync(HouseholdId.From(request.HouseholdId), cancellationToken);
        if (household is null)
        {
            return Error.NotFound("Household.NotFound", $"Household '{request.HouseholdId}' was not found.");
        }

        var memberIds = await _currentUser.GetHouseholdIdsAsync(cancellationToken);
        if (!memberIds.Contains(household.Id))
        {
            return Error.Forbidden("MealPlan.HouseholdAccessDenied", "You are not a member of the specified household.");
        }

        MealPlanId? clientId = request.Id is { } raw ? MealPlanId.From(raw) : null;
        if (clientId is { } id)
        {
            var existing = await _mealPlanRepository.GetByIdAsync(id, cancellationToken);
            if (existing is not null)
            {
                // The same offline create arriving twice is fine; someone else's plan with this id is not.
                return existing.HouseholdId == household.Id
                    ? new CreateMealPlanResponse(id.Value, existing.Name)
                    : Error.Conflict("MealPlan.IdInUse", "A meal plan with this id already exists.");
            }
        }

        var mealPlan = new MealPlan(request.Name, household.Id, clientId);

        await _mealPlanRepository.AddAsync(mealPlan, cancellationToken);
        await _mealPlanRepository.SaveChangesAsync(cancellationToken);

        return new CreateMealPlanResponse(mealPlan.Id.Value, mealPlan.Name);
    }
}
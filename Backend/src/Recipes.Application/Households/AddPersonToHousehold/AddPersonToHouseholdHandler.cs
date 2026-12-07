using ErrorOr;
using MediatR;
using Recipes.Application.Common;
using Recipes.Domain.Primitives;
using Recipes.Domain.Repositories;

namespace Recipes.Application.Households.AddPersonToHousehold;

public sealed class AddPersonToHouseholdHandler
    : IRequestHandler<AddPersonToHouseholdCommand, ErrorOr<Success>>
{
    private readonly IHouseholdRepository _householdRepository;
    private readonly IPersonRepository _personRepository;
    private readonly ICurrentUser _currentUser;

    public AddPersonToHouseholdHandler(
        IHouseholdRepository householdRepository,
        IPersonRepository personRepository,
        ICurrentUser currentUser)
    {
        _householdRepository = householdRepository;
        _personRepository = personRepository;
        _currentUser = currentUser;
    }

    public async Task<ErrorOr<Success>> Handle(
        AddPersonToHouseholdCommand request,
        CancellationToken cancellationToken)
    {
        var householdId = HouseholdId.From(request.HouseholdId);
        var memberIds = await _currentUser.GetHouseholdIdsAsync(cancellationToken);
        var household = memberIds.Contains(householdId)
            ? await _householdRepository.GetByIdAsync(householdId, cancellationToken)
            : null;
        if (household is null)
        {
            return Error.NotFound("Household.NotFound", $"Household '{request.HouseholdId}' was not found.");
        }

        var person = await _personRepository.GetByIdAsync(PersonId.From(request.PersonId), cancellationToken);
        if (person is null)
        {
            return Error.NotFound("Person.NotFound", $"Person '{request.PersonId}' was not found.");
        }

        household.AddPerson(person);
        await _householdRepository.SaveChangesAsync(cancellationToken);

        return Result.Success;
    }
}
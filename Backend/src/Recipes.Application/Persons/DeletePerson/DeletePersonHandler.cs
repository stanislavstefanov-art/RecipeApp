using ErrorOr;
using MediatR;
using Recipes.Application.Common;
using Recipes.Domain.Primitives;
using Recipes.Domain.Repositories;

namespace Recipes.Application.Persons.DeletePerson;

public sealed class DeletePersonHandler : IRequestHandler<DeletePersonCommand, ErrorOr<Deleted>>
{
    private readonly IPersonRepository _repository;
    private readonly IHouseholdRepository _householdRepository;
    private readonly ICurrentUser _currentUser;

    public DeletePersonHandler(
        IPersonRepository repository,
        IHouseholdRepository householdRepository,
        ICurrentUser currentUser)
    {
        _repository = repository;
        _householdRepository = householdRepository;
        _currentUser = currentUser;
    }

    public async Task<ErrorOr<Deleted>> Handle(DeletePersonCommand request, CancellationToken cancellationToken)
    {
        var id = PersonId.From(request.Id);
        var entity = await _repository.GetByIdAsync(id, cancellationToken);

        if (entity is null)
            return Error.NotFound("Person.NotFound", $"Person '{request.Id}' was not found.");

        var households = await _householdRepository.GetAllAsync(cancellationToken);
        var memberIds = await _currentUser.GetHouseholdIdsAsync(cancellationToken);

        // Only people of the user's own households (by the person's own link or by membership) can be removed.
        var allowed = (entity.HouseholdId is { } own && memberIds.Contains(own))
            || households.Any(h => memberIds.Contains(h.Id) && h.People.Any(p => p.PersonId == id));
        if (!allowed)
            return Error.NotFound("Person.NotFound", $"Person '{request.Id}' was not found.");

        foreach (var household in households.Where(h => h.People.Any(p => p.PersonId == id)))
        {
            household.RemovePerson(id);
        }

        _repository.Remove(entity);
        await _repository.SaveChangesAsync(cancellationToken);

        return Result.Deleted;
    }
}

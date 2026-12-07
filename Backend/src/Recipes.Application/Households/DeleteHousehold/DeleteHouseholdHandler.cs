using ErrorOr;
using MediatR;
using Recipes.Application.Common;
using Recipes.Domain.Primitives;
using Recipes.Domain.Repositories;

namespace Recipes.Application.Households.DeleteHousehold;

public sealed class DeleteHouseholdHandler : IRequestHandler<DeleteHouseholdCommand, ErrorOr<Deleted>>
{
    private readonly IHouseholdRepository _repository;
    private readonly ICurrentUser _currentUser;

    public DeleteHouseholdHandler(IHouseholdRepository repository, ICurrentUser currentUser)
    {
        _repository = repository;
        _currentUser = currentUser;
    }

    public async Task<ErrorOr<Deleted>> Handle(DeleteHouseholdCommand request, CancellationToken cancellationToken)
    {
        var id = HouseholdId.From(request.Id);
        var memberIds = await _currentUser.GetHouseholdIdsAsync(cancellationToken);
        if (!memberIds.Contains(id))
            return Error.NotFound("Household.NotFound", $"Household '{request.Id}' was not found.");

        var entity = await _repository.GetByIdAsync(id, cancellationToken);

        if (entity is null)
            return Error.NotFound("Household.NotFound", $"Household '{request.Id}' was not found.");

        _repository.Remove(entity);
        await _repository.SaveChangesAsync(cancellationToken);
        _currentUser.InvalidateHouseholdCache();

        return Result.Deleted;
    }
}

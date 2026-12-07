using ErrorOr;
using MediatR;
using Recipes.Application.Common;
using Recipes.Domain.Primitives;
using Recipes.Domain.Repositories;

namespace Recipes.Application.ReferenceData.GetReferenceData;

public sealed class GetReferenceDataHandler : IRequestHandler<GetReferenceDataQuery, ErrorOr<ReferenceDataDto>>
{
    private readonly IHouseholdRepository _households;
    private readonly IPersonRepository _persons;
    private readonly IProductRepository _products;
    private readonly ICurrentUser _currentUser;
    private readonly TimeProvider _time;

    public GetReferenceDataHandler(
        IHouseholdRepository households,
        IPersonRepository persons,
        IProductRepository products,
        ICurrentUser currentUser,
        TimeProvider time)
    {
        _households = households;
        _persons = persons;
        _products = products;
        _currentUser = currentUser;
        _time = time;
    }

    public async Task<ErrorOr<ReferenceDataDto>> Handle(GetReferenceDataQuery request, CancellationToken cancellationToken)
    {
        var serverTime = _time.GetUtcNow();

        var households = await _households.GetByUserIdAsync(_currentUser.UserId, cancellationToken);

        // People of those households: through the membership list and through the person's own household link.
        var memberIds = households.SelectMany(h => h.People.Select(p => p.PersonId)).Distinct().ToList();
        var fromMembership = memberIds.Count == 0
            ? []
            : await _persons.GetByIdsAsync(memberIds, cancellationToken);
        var fromHousehold = await _persons.GetByHouseholdIdsAsync(households.Select(h => h.Id).ToList(), cancellationToken);
        var persons = fromMembership
            .Concat(fromHousehold)
            .DistinctBy(p => p.Id)
            .OrderBy(p => p.Name)
            .ToList();

        var products = (await _products.GetAllAsync(cancellationToken))
            .OrderBy(p => p.Name)
            .ToList();

        return new ReferenceDataDto(
            serverTime,
            households
                .Select(h => new ReferenceHouseholdDto(h.Id.Value, h.Name, h.People.Select(p => p.PersonId.Value).ToList()))
                .ToList(),
            persons
                .Select(p => new ReferencePersonDto(
                    p.Id.Value,
                    p.Name,
                    p.DietaryPreferences.Select(d => (int)d).ToList(),
                    p.HealthConcerns.Select(c => (int)c).ToList(),
                    p.Notes,
                    p.DateOfBirth,
                    p.Gender is { } g ? (int)g : null))
                .ToList(),
            products.Select(p => new ReferenceProductDto(p.Id.Value, p.Name)).ToList());
    }
}

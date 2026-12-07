using FluentAssertions;
using Recipes.Application.Common;
using Recipes.Application.Households.AddPersonToHousehold;
using Recipes.Application.Households.DeleteHousehold;
using Recipes.Application.Persons.DeletePerson;
using Recipes.Domain.Entities;
using Recipes.Domain.Primitives;
using Recipes.Domain.Repositories;

namespace Recipes.Application.Tests.Households;

/// Households and people can only be changed by a member of the household.
public sealed class HouseholdMembershipTests
{
    private readonly Household _mine = new("Mine");
    private readonly Household _theirs = new("Theirs");
    private readonly Households _households;
    private readonly People _people = new();

    public HouseholdMembershipTests() => _households = new Households([_mine, _theirs]);

    private FakeUser Me() => new([_mine.Id]);

    [Fact]
    public async Task A_member_can_delete_their_household()
    {
        var result = await new DeleteHouseholdHandler(_households, Me()).Handle(new DeleteHouseholdCommand(_mine.Id.Value), default);

        result.IsError.Should().BeFalse();
        _households.All.Should().NotContain(_mine);
    }

    [Fact]
    public async Task Someone_elses_household_looks_missing_and_stays()
    {
        var result = await new DeleteHouseholdHandler(_households, Me()).Handle(new DeleteHouseholdCommand(_theirs.Id.Value), default);

        result.FirstError.Code.Should().Be("Household.NotFound");
        _households.All.Should().Contain(_theirs);
    }

    [Fact]
    public async Task A_person_cannot_be_added_to_a_household_the_user_is_not_in()
    {
        var person = new Person("Anna", householdId: _mine.Id);
        _people.All.Add(person);

        var result = await new AddPersonToHouseholdHandler(_households, _people, Me())
            .Handle(new AddPersonToHouseholdCommand(_theirs.Id.Value, person.Id.Value), default);

        result.FirstError.Code.Should().Be("Household.NotFound");
        _theirs.People.Should().BeEmpty();
    }

    [Fact]
    public async Task A_person_can_be_added_to_the_users_household()
    {
        var person = new Person("Anna", householdId: _theirs.Id);
        _people.All.Add(person);

        var result = await new AddPersonToHouseholdHandler(_households, _people, Me())
            .Handle(new AddPersonToHouseholdCommand(_mine.Id.Value, person.Id.Value), default);

        result.IsError.Should().BeFalse();
        _mine.People.Should().ContainSingle(p => p.PersonId == person.Id);
    }

    [Fact]
    public async Task A_person_of_the_users_household_can_be_deleted_and_leaves_its_memberships()
    {
        var person = new Person("Anna", householdId: _mine.Id);
        _people.All.Add(person);
        _mine.AddPerson(person);

        var result = await new DeletePersonHandler(_people, _households, Me()).Handle(new DeletePersonCommand(person.Id.Value), default);

        result.IsError.Should().BeFalse();
        _people.All.Should().BeEmpty();
        _mine.People.Should().BeEmpty();
    }

    [Fact]
    public async Task A_person_known_only_through_membership_can_be_deleted_by_a_member()
    {
        var person = new Person("Anna", householdId: _theirs.Id);
        _people.All.Add(person);
        _mine.AddPerson(person);

        var result = await new DeletePersonHandler(_people, _households, Me()).Handle(new DeletePersonCommand(person.Id.Value), default);

        result.IsError.Should().BeFalse();
    }

    [Fact]
    public async Task Someone_elses_person_looks_missing_and_stays()
    {
        var person = new Person("Boris", householdId: _theirs.Id);
        _people.All.Add(person);
        _theirs.AddPerson(person);

        var result = await new DeletePersonHandler(_people, _households, Me()).Handle(new DeletePersonCommand(person.Id.Value), default);

        result.FirstError.Code.Should().Be("Person.NotFound");
        _people.All.Should().Contain(person);
    }

    private sealed class FakeUser(IReadOnlyList<HouseholdId> households) : ICurrentUser
    {
        public UserId UserId { get; } = UserId.New();
        public Task<IReadOnlyList<HouseholdId>> GetHouseholdIdsAsync(CancellationToken ct) => Task.FromResult(households);
        public void InvalidateHouseholdCache() { }
    }

    private sealed class Households(IEnumerable<Household> items) : IHouseholdRepository
    {
        public List<Household> All { get; } = items.ToList();

        public Task<Household?> GetByIdAsync(HouseholdId id, CancellationToken cancellationToken = default)
            => Task.FromResult(All.SingleOrDefault(x => x.Id == id));

        public Task<IReadOnlyList<Household>> GetAllAsync(CancellationToken cancellationToken = default)
            => Task.FromResult((IReadOnlyList<Household>)All);

        public Task<IReadOnlyList<Household>> GetByUserIdAsync(UserId userId, CancellationToken cancellationToken = default)
            => Task.FromResult((IReadOnlyList<Household>)All);

        public Task AddAsync(Household household, CancellationToken cancellationToken = default)
        {
            All.Add(household);
            return Task.CompletedTask;
        }

        public void Remove(Household household) => All.Remove(household);

        public void RemoveRange(IEnumerable<Household> households) => All.RemoveAll(households.Contains);

        public Task SaveChangesAsync(CancellationToken cancellationToken = default) => Task.CompletedTask;
    }

    private sealed class People : IPersonRepository
    {
        public List<Person> All { get; } = [];

        public Task<Person?> GetByIdAsync(PersonId id, CancellationToken cancellationToken = default)
            => Task.FromResult(All.SingleOrDefault(x => x.Id == id));

        public Task<IReadOnlyList<Person>> GetAllAsync(CancellationToken cancellationToken = default)
            => Task.FromResult((IReadOnlyList<Person>)All);

        public Task<IReadOnlyList<Person>> GetByIdsAsync(IEnumerable<PersonId> ids, CancellationToken cancellationToken = default)
        {
            var set = ids.ToHashSet();
            return Task.FromResult((IReadOnlyList<Person>)All.Where(x => set.Contains(x.Id)).ToList());
        }

        public Task<IReadOnlyList<Person>> GetByHouseholdIdsAsync(IReadOnlyList<HouseholdId> householdIds, CancellationToken cancellationToken = default)
            => Task.FromResult((IReadOnlyList<Person>)All.Where(x => x.HouseholdId is { } h && householdIds.Contains(h)).ToList());

        public Task AddAsync(Person person, CancellationToken cancellationToken = default)
        {
            All.Add(person);
            return Task.CompletedTask;
        }

        public void Remove(Person person) => All.Remove(person);

        public void RemoveRange(IEnumerable<Person> persons) => All.RemoveAll(persons.Contains);

        public Task SaveChangesAsync(CancellationToken cancellationToken = default) => Task.CompletedTask;
    }
}

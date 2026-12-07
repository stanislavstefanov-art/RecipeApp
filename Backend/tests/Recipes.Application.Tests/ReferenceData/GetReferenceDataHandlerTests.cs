using FluentAssertions;
using Recipes.Application.Common;
using Recipes.Application.ReferenceData.GetReferenceData;
using Recipes.Domain.Entities;
using Recipes.Domain.Enums;
using Recipes.Domain.Primitives;
using Recipes.Domain.Repositories;

namespace Recipes.Application.Tests.ReferenceData;

public sealed class GetReferenceDataHandlerTests
{
    private static readonly DateTimeOffset Now = new(2026, 12, 7, 12, 0, 0, TimeSpan.Zero);

    [Fact]
    public async Task Handle_ReturnsMyHouseholds_TheirPeopleWithProfiles_AndProductNames()
    {
        var home = new Household("Home");
        var elena = new Person("Elena", [DietaryPreference.Vegetarian], [HealthConcern.Diabetes], "no nuts", home.Id, new DateOnly(1990, 4, 1), Gender.Female);
        var milo = new Person("Milo");
        home.AddPerson(elena);
        home.AddPerson(milo);
        var handler = Handler([home], [elena, milo], [new Product("Milk"), new Product("Bread")]);

        var result = await handler.Handle(new GetReferenceDataQuery(), CancellationToken.None);

        result.IsError.Should().BeFalse();
        result.Value.ServerTime.Should().Be(Now);
        var household = result.Value.Households.Should().ContainSingle().Subject;
        household.Name.Should().Be("Home");
        household.PersonIds.Should().BeEquivalentTo([elena.Id.Value, milo.Id.Value]);
        result.Value.Persons.Select(p => p.Name).Should().Equal("Elena", "Milo");
        var profile = result.Value.Persons.First();
        profile.DietaryPreferences.Should().Equal((int)DietaryPreference.Vegetarian);
        profile.HealthConcerns.Should().Equal((int)HealthConcern.Diabetes);
        profile.Notes.Should().Be("no nuts");
        profile.DateOfBirth.Should().Be(new DateOnly(1990, 4, 1));
        profile.Gender.Should().Be((int)Gender.Female);
        result.Value.Products.Select(p => p.Name).Should().Equal("Bread", "Milk");
    }

    [Fact]
    public async Task Handle_APersonLinkedToTheHouseholdButNotInItsMembershipListIsStillIncluded_Once()
    {
        var home = new Household("Home");
        var linked = new Person("Linked", householdId: home.Id);
        var handler = Handler([home], [linked], []);

        var result = await handler.Handle(new GetReferenceDataQuery(), CancellationToken.None);

        result.Value.Persons.Should().ContainSingle().Which.Name.Should().Be("Linked");
    }

    [Fact]
    public async Task Handle_NoHouseholds_IsEmptyNotAnError()
    {
        var result = await Handler([], [], []).Handle(new GetReferenceDataQuery(), CancellationToken.None);

        result.IsError.Should().BeFalse();
        result.Value.Households.Should().BeEmpty();
        result.Value.Persons.Should().BeEmpty();
    }

    private static GetReferenceDataHandler Handler(IReadOnlyList<Household> households, IReadOnlyList<Person> persons, IReadOnlyList<Product> products) =>
        new(new FakeHouseholds(households), new FakePersons(persons), new FakeProducts(products), new FakeUser(), new FixedTime());

    private sealed class FakeHouseholds(IReadOnlyList<Household> all) : IHouseholdRepository
    {
        public Task<Household?> GetByIdAsync(HouseholdId id, CancellationToken cancellationToken = default) => Task.FromResult(all.FirstOrDefault(h => h.Id == id));
        public Task<IReadOnlyList<Household>> GetAllAsync(CancellationToken cancellationToken = default) => Task.FromResult(all);
        public Task<IReadOnlyList<Household>> GetByUserIdAsync(UserId userId, CancellationToken cancellationToken = default) => Task.FromResult(all);
        public Task AddAsync(Household household, CancellationToken cancellationToken = default) => Task.CompletedTask;
        public void Remove(Household household) { }
        public void RemoveRange(IEnumerable<Household> households) { }
        public Task SaveChangesAsync(CancellationToken cancellationToken = default) => Task.CompletedTask;
    }

    private sealed class FakePersons(IReadOnlyList<Person> all) : IPersonRepository
    {
        public Task<Person?> GetByIdAsync(PersonId id, CancellationToken cancellationToken = default) => Task.FromResult(all.FirstOrDefault(p => p.Id == id));
        public Task<IReadOnlyList<Person>> GetAllAsync(CancellationToken cancellationToken = default) => Task.FromResult(all);
        public Task<IReadOnlyList<Person>> GetByIdsAsync(IEnumerable<PersonId> ids, CancellationToken cancellationToken = default)
            => Task.FromResult<IReadOnlyList<Person>>(all.Where(p => ids.Contains(p.Id)).ToList());
        public Task<IReadOnlyList<Person>> GetByHouseholdIdsAsync(IReadOnlyList<HouseholdId> householdIds, CancellationToken cancellationToken = default)
            => Task.FromResult<IReadOnlyList<Person>>(all.Where(p => p.HouseholdId.HasValue && householdIds.Contains(p.HouseholdId.Value)).ToList());
        public Task AddAsync(Person person, CancellationToken cancellationToken = default) => Task.CompletedTask;
        public void Remove(Person person) { }
        public void RemoveRange(IEnumerable<Person> persons) { }
        public Task SaveChangesAsync(CancellationToken cancellationToken = default) => Task.CompletedTask;
    }

    private sealed class FakeProducts(IReadOnlyList<Product> all) : IProductRepository
    {
        public Task<Product?> GetByIdAsync(ProductId id, CancellationToken cancellationToken = default) => Task.FromResult(all.FirstOrDefault(p => p.Id == id));
        public Task<Product?> GetByNameAsync(string name, CancellationToken cancellationToken = default) => Task.FromResult(all.FirstOrDefault(p => p.Name == name));
        public Task AddAsync(Product product, CancellationToken cancellationToken = default) => Task.CompletedTask;
        public Task<IReadOnlyList<Product>> GetAllAsync(CancellationToken cancellationToken = default) => Task.FromResult(all);
        public Task SaveChangesAsync(CancellationToken cancellationToken = default) => Task.CompletedTask;
    }

    private sealed class FakeUser : ICurrentUser
    {
        public UserId UserId { get; } = UserId.New();
        public Task<IReadOnlyList<HouseholdId>> GetHouseholdIdsAsync(CancellationToken ct) => Task.FromResult<IReadOnlyList<HouseholdId>>([]);
        public void InvalidateHouseholdCache() { }
    }

    private sealed class FixedTime : TimeProvider
    {
        public override DateTimeOffset GetUtcNow() => Now;
    }
}

using FluentAssertions;
using Recipes.Application.Common;
using Recipes.Application.MealPlans.CreateMealPlan;
using Recipes.Domain.Entities;
using Recipes.Domain.Primitives;
using Recipes.Domain.Repositories;

namespace Recipes.Application.Tests.MealPlans.CreateMealPlan;

public sealed class CreateMealPlanHandlerTests
{
    [Fact]
    public async Task Should_Create_MealPlan()
    {
        var household = new Household("Family");
        var mealPlanRepository = new FakeMealPlanRepository();
        var householdRepository = new FakeHouseholdRepository([household]);

        var handler = new CreateMealPlanHandler(mealPlanRepository, householdRepository, new FakeUser([household.Id]));

        var result = await handler.Handle(
            new CreateMealPlanCommand("Weekly meals", household.Id.Value),
            CancellationToken.None);

        result.IsError.Should().BeFalse();
        result.Value.Name.Should().Be("Weekly meals");
    }

    [Fact]
    public async Task Should_Use_The_Client_Id_And_Treat_A_Replay_As_Success()
    {
        var household = new Household("Family");
        var plans = new FakeMealPlanRepository();
        var handler = new CreateMealPlanHandler(plans, new FakeHouseholdRepository([household]), new FakeUser([household.Id]));
        var id = Guid.NewGuid();
        var command = new CreateMealPlanCommand("Weekly meals", household.Id.Value, id);

        var first = await handler.Handle(command, CancellationToken.None);
        var replay = await handler.Handle(command, CancellationToken.None);

        first.Value.Id.Should().Be(id);
        replay.IsError.Should().BeFalse();
        replay.Value.Id.Should().Be(id);
        (await plans.GetAllAsync()).Should().HaveCount(1);
    }

    [Fact]
    public async Task Should_Refuse_A_Household_The_User_Is_Not_In()
    {
        var household = new Household("Family");
        var handler = new CreateMealPlanHandler(new FakeMealPlanRepository(), new FakeHouseholdRepository([household]), new FakeUser([]));

        var result = await handler.Handle(new CreateMealPlanCommand("Plan", household.Id.Value), CancellationToken.None);

        result.IsError.Should().BeTrue();
        result.FirstError.Code.Should().Be("MealPlan.HouseholdAccessDenied");
    }

    [Fact]
    public async Task Should_Refuse_An_Id_Already_Used_By_A_Plan_Of_Another_Household()
    {
        var mine = new Household("Mine");
        var theirs = new Household("Theirs");
        var plans = new FakeMealPlanRepository();
        var other = new MealPlan("Other", theirs.Id);
        await plans.AddAsync(other);
        var handler = new CreateMealPlanHandler(plans, new FakeHouseholdRepository([mine, theirs]), new FakeUser([mine.Id]));

        var result = await handler.Handle(new CreateMealPlanCommand("Plan", mine.Id.Value, other.Id.Value), CancellationToken.None);

        result.IsError.Should().BeTrue();
        result.FirstError.Code.Should().Be("MealPlan.IdInUse");
    }

    private sealed class FakeUser(IReadOnlyList<HouseholdId> households) : ICurrentUser
    {
        public UserId UserId { get; } = UserId.New();
        public Task<IReadOnlyList<HouseholdId>> GetHouseholdIdsAsync(CancellationToken ct) => Task.FromResult(households);
        public void InvalidateHouseholdCache() { }
    }

    private sealed class FakeMealPlanRepository : IMealPlanRepository
    {
        private readonly List<MealPlan> _mealPlans = [];

        public Task<MealPlan?> GetByIdAsync(MealPlanId id, CancellationToken cancellationToken = default)
            => Task.FromResult(_mealPlans.SingleOrDefault(x => x.Id == id));

        public Task AddAsync(MealPlan mealPlan, CancellationToken cancellationToken = default)
        {
            _mealPlans.Add(mealPlan);
            return Task.CompletedTask;
        }

        public Task<IReadOnlyList<MealPlan>> GetAllAsync(CancellationToken cancellationToken = default)
            => Task.FromResult((IReadOnlyList<MealPlan>)_mealPlans);

        public Task<IReadOnlyList<MealPlan>> GetByHouseholdIdsAsync(IReadOnlyList<HouseholdId> householdIds, CancellationToken cancellationToken = default)
            => Task.FromResult((IReadOnlyList<MealPlan>)_mealPlans);

        public void Remove(MealPlan mealPlan) => _mealPlans.Remove(mealPlan);
        public void RemoveRange(IEnumerable<MealPlan> mealPlans) => _mealPlans.RemoveAll(mealPlans.Contains);

        public Task SaveChangesAsync(CancellationToken cancellationToken = default)
            => Task.CompletedTask;
    }

    private sealed class FakeHouseholdRepository : IHouseholdRepository
    {
        private readonly List<Household> _households;

        public FakeHouseholdRepository(IEnumerable<Household> households)
        {
            _households = households.ToList();
        }

        public Task<Household?> GetByIdAsync(HouseholdId id, CancellationToken cancellationToken = default)
            => Task.FromResult(_households.SingleOrDefault(x => x.Id == id));

        public Task<IReadOnlyList<Household>> GetAllAsync(CancellationToken cancellationToken = default)
            => Task.FromResult((IReadOnlyList<Household>)_households);
        public Task<IReadOnlyList<Household>> GetByUserIdAsync(UserId userId, CancellationToken cancellationToken = default)
            => Task.FromResult((IReadOnlyList<Household>)_households);


        public Task AddAsync(Household household, CancellationToken cancellationToken = default)
        {
            _households.Add(household);
            return Task.CompletedTask;
        }

        public void Remove(Household household) => _households.Remove(household);
        public void RemoveRange(IEnumerable<Household> households) => _households.RemoveAll(households.Contains);

        public Task SaveChangesAsync(CancellationToken cancellationToken = default)
            => Task.CompletedTask;
    }
}
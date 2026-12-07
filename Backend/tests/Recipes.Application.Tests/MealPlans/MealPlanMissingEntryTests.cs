using FluentAssertions;
using Recipes.Application.MealPlans.RemoveMealPlanEntry;
using Recipes.Application.MealPlans.SwapMealPlanEntries;
using Recipes.Domain.Entities;
using Recipes.Domain.Primitives;
using Recipes.Domain.Repositories;

namespace Recipes.Application.Tests.MealPlans;

public sealed class MealPlanMissingEntryTests
{
    private readonly MealPlan _plan = new("Week", HouseholdId.New());

    [Fact]
    public async Task Remove_AnEntryThatIsNotThere_Is404NotAServerError()
    {
        var handler = new RemoveMealPlanEntryHandler(new Repo(_plan));

        var result = await handler.Handle(new RemoveMealPlanEntryCommand(_plan.Id.Value, Guid.NewGuid()), CancellationToken.None);

        result.IsError.Should().BeTrue();
        result.FirstError.Code.Should().Be("MealPlanEntry.NotFound");
    }

    [Fact]
    public async Task Swap_WithAnEntryThatIsNotThere_Is404NotAServerError()
    {
        var handler = new SwapMealPlanEntriesHandler(new Repo(_plan));

        var result = await handler.Handle(new SwapMealPlanEntriesCommand(_plan.Id.Value, Guid.NewGuid(), Guid.NewGuid()), CancellationToken.None);

        result.IsError.Should().BeTrue();
        result.FirstError.Code.Should().Be("MealPlanEntry.NotFound");
    }

    private sealed class Repo(MealPlan plan) : IMealPlanRepository
    {
        public Task<MealPlan?> GetByIdAsync(MealPlanId id, CancellationToken cancellationToken = default) => Task.FromResult<MealPlan?>(plan);
        public Task AddAsync(MealPlan mealPlan, CancellationToken cancellationToken = default) => Task.CompletedTask;
        public Task<IReadOnlyList<MealPlan>> GetAllAsync(CancellationToken cancellationToken = default) => Task.FromResult<IReadOnlyList<MealPlan>>([plan]);
        public Task<IReadOnlyList<MealPlan>> GetByHouseholdIdsAsync(IReadOnlyList<HouseholdId> householdIds, CancellationToken cancellationToken = default) => Task.FromResult<IReadOnlyList<MealPlan>>([plan]);
        public void Remove(MealPlan mealPlan) { }
        public void RemoveRange(IEnumerable<MealPlan> mealPlans) { }
        public Task SaveChangesAsync(CancellationToken cancellationToken = default) => Task.CompletedTask;
    }
}

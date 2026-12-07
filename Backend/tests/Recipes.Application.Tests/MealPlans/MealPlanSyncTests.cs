using FluentAssertions;
using Microsoft.EntityFrameworkCore;
using Recipes.Application.Abstractions;
using Recipes.Application.Common;
using Recipes.Application.MealPlans.SyncMealPlans;
using Recipes.Domain.Entities;
using Recipes.Domain.Enums;
using Recipes.Domain.Events;
using Recipes.Domain.Primitives;
using Recipes.Domain.Repositories;
using Recipes.Infrastructure.Persistence;

namespace Recipes.Application.Tests.MealPlans;

public sealed class MealPlanSyncTests
{
    private static readonly DateTimeOffset T0 = new(2026, 12, 1, 10, 0, 0, TimeSpan.Zero);
    private readonly MutableTime _time = new(T0);
    private readonly string _dbName = Guid.NewGuid().ToString();
    private readonly HouseholdId _mine = HouseholdId.New();
    private readonly HouseholdId _theirs = HouseholdId.New();

    // ---- stamping

    [Fact]
    public async Task SaveChanges_NewPlan_SetsUpdatedAt()
    {
        var id = await SeedAsync();

        (await LoadAsync(id)).UpdatedAt.Should().Be(T0);
    }

    [Fact]
    public async Task SaveChanges_RemovingAnEntry_BumpsThePlan()
    {
        var id = await SeedAsync(p => AddMeal(p, "Soup", new DateOnly(2026, 12, 2)));
        _time.Now = T0.AddHours(1);

        await using (var db = NewContext())
        {
            var plan = await db.MealPlans.Include(p => p.Entries).ThenInclude(e => e.PersonAssignments).SingleAsync(p => p.Id == id);
            plan.RemoveEntry(plan.Entries.Single().Id);
            await db.SaveChangesAsync();
        }

        (await LoadAsync(id)).UpdatedAt.Should().Be(T0.AddHours(1));
    }

    [Fact]
    public async Task SaveChanges_SwappingTwoEntries_BumpsThePlanEvenThoughOnlyEntriesChanged()
    {
        var id = await SeedAsync(p =>
        {
            AddMeal(p, "Soup", new DateOnly(2026, 12, 2));
            AddMeal(p, "Salad", new DateOnly(2026, 12, 3));
        });
        _time.Now = T0.AddHours(2);

        await using (var db = NewContext())
        {
            var plan = await db.MealPlans.Include(p => p.Entries).ThenInclude(e => e.PersonAssignments).SingleAsync(p => p.Id == id);
            var entries = plan.Entries.ToList();
            plan.SwapEntries(entries[0].Id, entries[1].Id);
            await db.SaveChangesAsync();
        }

        (await LoadAsync(id)).UpdatedAt.Should().Be(T0.AddHours(2));
    }

    [Fact]
    public async Task SaveChanges_WithNothingChanged_LeavesUpdatedAtAlone()
    {
        var id = await SeedAsync();
        _time.Now = T0.AddDays(1);

        await using (var db = NewContext())
        {
            await db.MealPlans.SingleAsync(p => p.Id == id);
            await db.SaveChangesAsync();
        }

        (await LoadAsync(id)).UpdatedAt.Should().Be(T0);
    }

    // ---- sync handler

    [Fact]
    public async Task Sync_ReturnsOnlyVisiblePlans_WithNamesAndAssignments()
    {
        var soup = new Recipe("Soup", _mine);
        var mom = new Person("Mom");
        var plan = new MealPlan("Week 1", _mine);
        plan.AddRecipe(soup, new DateOnly(2026, 12, 2), MealType.Dinner, MealScope.Shared, [(mom.Id, soup.Id, null, 1.5m, null)]);
        var foreign = new MealPlan("Foreign", _theirs);
        var handler = Handler([plan, foreign], new Names([soup], [mom]));

        var result = await handler.Handle(new SyncMealPlansQuery(null, null), CancellationToken.None);

        result.IsError.Should().BeFalse();
        var item = result.Value.Items.Should().ContainSingle().Subject;
        item.Id.Should().Be(plan.Id.Value);
        var entry = item.Entries.Should().ContainSingle().Subject;
        entry.RecipeName.Should().Be("Soup");
        entry.MealType.Should().Be((int)MealType.Dinner);
        entry.Assignments.Should().ContainSingle().Which.Should().BeEquivalentTo(new MealPlanSyncAssignmentDto(mom.Id.Value, "Mom", 1.5m, soup.Id.Value, "Soup", null, null));
        result.Value.LiveIds.Should().Equal(plan.Id.Value);
    }

    [Fact]
    public async Task Sync_IdsOnly_ReturnsJustThoseVisible_AndChangedSinceWithIdsIsTheUnion()
    {
        var a = new MealPlan("A", _mine);
        var b = new MealPlan("B", _mine);
        var foreign = new MealPlan("Foreign", _theirs);
        var handler = Handler([a, b, foreign], new Names([], []), changed: [a]);

        var idsOnly = await handler.Handle(new SyncMealPlansQuery(null, [b.Id.Value, foreign.Id.Value]), CancellationToken.None);
        idsOnly.Value.Items.Select(i => i.Id).Should().Equal(b.Id.Value);
        idsOnly.Value.LiveIds.Should().BeEquivalentTo([a.Id.Value, b.Id.Value]);

        var union = await handler.Handle(new SyncMealPlansQuery(T0.AddDays(-1), [b.Id.Value]), CancellationToken.None);
        union.Value.Items.Select(i => i.Id).Should().BeEquivalentTo([a.Id.Value, b.Id.Value]);
    }

    [Fact]
    public async Task SyncValidator_RejectsFutureWatermarkAndTooManyIds()
    {
        var validator = new SyncMealPlansValidator(new FixedTime(T0));

        (await validator.ValidateAsync(new SyncMealPlansQuery(T0.AddDays(1), null))).IsValid.Should().BeFalse();
        (await validator.ValidateAsync(new SyncMealPlansQuery(null, Enumerable.Range(0, 201).Select(_ => Guid.NewGuid()).ToList()))).IsValid.Should().BeFalse();
        (await validator.ValidateAsync(new SyncMealPlansQuery(T0.AddHours(-1), [Guid.NewGuid()]))).IsValid.Should().BeTrue();
    }

    // ---- helpers

    private SyncMealPlansHandler Handler(IReadOnlyList<MealPlan> all, Names names, IReadOnlyList<MealPlan>? changed = null) =>
        new(new FakeReader(all, changed ?? all, names), new FakeUser([_mine]), new FixedTime(T0));

    private static void AddMeal(MealPlan plan, string recipeName, DateOnly date)
    {
        var recipe = new Recipe(recipeName);
        var person = new Person("Mom");
        plan.AddRecipe(recipe, date, MealType.Dinner, MealScope.Shared, [(person.Id, recipe.Id, null, 1m, null)]);
    }

    private RecipesDbContext NewContext() =>
        new(new DbContextOptionsBuilder<RecipesDbContext>().UseInMemoryDatabase(_dbName).Options, new NoOpDispatcher(), _time);

    private async Task<MealPlanId> SeedAsync(Action<MealPlan>? configure = null)
    {
        await using var db = NewContext();
        var plan = new MealPlan("Week 1", _mine);
        configure?.Invoke(plan);
        db.MealPlans.Add(plan);
        await db.SaveChangesAsync();
        return plan.Id;
    }

    private async Task<MealPlan> LoadAsync(MealPlanId id)
    {
        await using var db = NewContext();
        return await db.MealPlans.AsNoTracking().SingleAsync(p => p.Id == id);
    }

    public sealed class Names(IEnumerable<Recipe> recipes, IEnumerable<Person> persons)
    {
        public MealPlanNames Build() => new(
            recipes.ToDictionary(r => r.Id, r => r.Name.Value),
            persons.ToDictionary(p => p.Id, p => p.Name));
    }

    private sealed class FakeReader(IReadOnlyList<MealPlan> all, IReadOnlyList<MealPlan> changed, Names names) : IMealPlanSyncReader
    {
        public Task<IReadOnlyList<MealPlanSyncIndexEntry>> GetSyncIndexAsync(CancellationToken cancellationToken = default)
            => Task.FromResult<IReadOnlyList<MealPlanSyncIndexEntry>>(all.Select(p => new MealPlanSyncIndexEntry(p.Id, p.HouseholdId)).ToList());

        public Task<IReadOnlyList<MealPlan>> GetChangedWithEntriesAsync(DateTimeOffset? changedSince, CancellationToken cancellationToken = default)
            => Task.FromResult(changed);

        public Task<IReadOnlyList<MealPlan>> GetByIdsWithEntriesAsync(IReadOnlyCollection<MealPlanId> ids, CancellationToken cancellationToken = default)
            => Task.FromResult<IReadOnlyList<MealPlan>>(all.Where(p => ids.Contains(p.Id)).ToList());

        public Task<MealPlanNames> GetNamesAsync(IReadOnlyCollection<RecipeId> recipeIds, IReadOnlyCollection<PersonId> personIds, CancellationToken cancellationToken = default)
            => Task.FromResult(names.Build());
    }

    private sealed class FakeUser(IReadOnlyList<HouseholdId> households) : ICurrentUser
    {
        public UserId UserId { get; } = UserId.New();
        public Task<IReadOnlyList<HouseholdId>> GetHouseholdIdsAsync(CancellationToken ct) => Task.FromResult(households);
        public void InvalidateHouseholdCache() { }
    }

    private sealed class FixedTime(DateTimeOffset now) : TimeProvider
    {
        public override DateTimeOffset GetUtcNow() => now;
    }

    private sealed class MutableTime(DateTimeOffset now) : TimeProvider
    {
        public DateTimeOffset Now { get; set; } = now;
        public override DateTimeOffset GetUtcNow() => Now;
    }

    private sealed class NoOpDispatcher : IDomainEventDispatcher
    {
        public Task DispatchAsync(IReadOnlyList<IDomainEvent> events, CancellationToken cancellationToken = default) => Task.CompletedTask;
    }
}

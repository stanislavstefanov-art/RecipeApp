using FluentAssertions;
using Microsoft.EntityFrameworkCore;
using Recipes.Application.Abstractions;
using Recipes.Domain.Entities;
using Recipes.Domain.Events;
using Recipes.Domain.Primitives;
using Recipes.Infrastructure.Persistence;

namespace Recipes.Application.Tests.Persistence;

public sealed class RecipeSyncFieldsStampingTests
{
    private static readonly DateTimeOffset T0 = new(2026, 12, 1, 10, 0, 0, TimeSpan.Zero);
    private readonly MutableTimeProvider _time = new(T0);
    private readonly string _dbName = Guid.NewGuid().ToString();

    [Fact]
    public async Task SaveChanges_NewRecipe_SetsVersionOneAndUpdatedAt()
    {
        var id = await SeedAsync();

        await using var db = NewContext();
        var recipe = await LoadAsync(db, id);

        recipe.Version.Should().Be(1);
        recipe.UpdatedAt.Should().Be(T0);
    }

    [Fact]
    public async Task SaveChanges_Rename_IncrementsVersionAndBumpsUpdatedAt()
    {
        var id = await SeedAsync();
        _time.Now = T0.AddHours(1);

        await using (var db = NewContext())
        {
            (await LoadAsync(db, id)).Rename("Better soup");
            await db.SaveChangesAsync();
        }

        await using var check = NewContext();
        var recipe = await LoadAsync(check, id);
        recipe.Version.Should().Be(2);
        recipe.UpdatedAt.Should().Be(T0.AddHours(1));
    }

    [Fact]
    public async Task SaveChanges_AddIngredient_BumpsRoot()
    {
        var id = await SeedAsync();
        _time.Now = T0.AddMinutes(5);

        await using (var db = NewContext())
        {
            (await LoadAsync(db, id)).AddIngredient("Salt", 1, "tsp");
            await db.SaveChangesAsync();
        }

        await using var check = NewContext();
        var recipe = await LoadAsync(check, id);
        recipe.Version.Should().Be(2);
        recipe.UpdatedAt.Should().Be(T0.AddMinutes(5));
    }

    [Fact]
    public async Task SaveChanges_RemoveIngredient_BumpsRoot()
    {
        var id = await SeedAsync(r => r.AddIngredient("Salt", 1, "tsp"));
        _time.Now = T0.AddMinutes(5);

        await using (var db = NewContext())
        {
            var recipe = await LoadAsync(db, id);
            recipe.RemoveIngredient(recipe.Ingredients.Single().Id);
            await db.SaveChangesAsync();
        }

        await using var check = NewContext();
        (await LoadAsync(check, id)).Version.Should().Be(2);
    }

    [Fact]
    public async Task SaveChanges_UpdateStep_BumpsRoot()
    {
        var id = await SeedAsync(r => r.AddStep("Boil water"));
        _time.Now = T0.AddMinutes(5);

        await using (var db = NewContext())
        {
            var recipe = await LoadAsync(db, id);
            recipe.UpdateStep(recipe.Steps.Single().Id, "Boil salted water");
            await db.SaveChangesAsync();
        }

        await using var check = NewContext();
        (await LoadAsync(check, id)).Version.Should().Be(2);
    }

    [Fact]
    public async Task SaveChanges_Rate_BumpsRoot()
    {
        var id = await SeedAsync();
        _time.Now = T0.AddMinutes(5);

        await using (var db = NewContext())
        {
            (await LoadAsync(db, id)).Rate(UserId.New(), 5, null, _time.Now);
            await db.SaveChangesAsync();
        }

        await using var check = NewContext();
        (await LoadAsync(check, id)).Version.Should().Be(2);
    }

    [Fact]
    public async Task SaveChanges_TwoChangesInOneSave_IncrementsOnce()
    {
        var id = await SeedAsync();

        await using (var db = NewContext())
        {
            var recipe = await LoadAsync(db, id);
            recipe.Rename("Other");
            recipe.AddStep("Serve");
            await db.SaveChangesAsync();
        }

        await using var check = NewContext();
        (await LoadAsync(check, id)).Version.Should().Be(2);
    }

    [Fact]
    public async Task SaveChanges_UnrelatedEntity_LeavesRecipeUntouched()
    {
        var id = await SeedAsync();
        _time.Now = T0.AddHours(3);

        await using (var db = NewContext())
        {
            _ = await LoadAsync(db, id);
            db.Households.Add(new Household("Other"));
            await db.SaveChangesAsync();
        }

        await using var check = NewContext();
        var recipe = await LoadAsync(check, id);
        recipe.Version.Should().Be(1);
        recipe.UpdatedAt.Should().Be(T0);
    }

    private RecipesDbContext NewContext() =>
        new(new DbContextOptionsBuilder<RecipesDbContext>().UseInMemoryDatabase(_dbName).Options,
            new NoOpDispatcher(),
            _time);

    private async Task<RecipeId> SeedAsync(Action<Recipe>? configure = null)
    {
        await using var db = NewContext();
        var recipe = new Recipe("Soup");
        configure?.Invoke(recipe);
        db.Recipes.Add(recipe);
        await db.SaveChangesAsync();
        return recipe.Id;
    }

    private static Task<Recipe> LoadAsync(RecipesDbContext db, RecipeId id) =>
        db.Recipes
            .Include(r => r.Ingredients)
            .Include(r => r.Steps)
            .Include(r => r.Ratings)
            .SingleAsync(r => r.Id == id);

    private sealed class MutableTimeProvider(DateTimeOffset now) : TimeProvider
    {
        public DateTimeOffset Now { get; set; } = now;
        public override DateTimeOffset GetUtcNow() => Now;
    }

    private sealed class NoOpDispatcher : IDomainEventDispatcher
    {
        public Task DispatchAsync(IReadOnlyList<IDomainEvent> events, CancellationToken cancellationToken = default)
            => Task.CompletedTask;
    }
}

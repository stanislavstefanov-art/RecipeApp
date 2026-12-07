using FluentAssertions;
using Microsoft.EntityFrameworkCore;
using Recipes.Application.Abstractions;
using Recipes.Domain.Entities;
using Recipes.Domain.Events;
using Recipes.Domain.Primitives;
using Recipes.Infrastructure.Persistence;

namespace Recipes.Application.Tests.Persistence;

public sealed class ShoppingListSyncFieldsStampingTests
{
    private static readonly DateTimeOffset T0 = new(2026, 12, 1, 10, 0, 0, TimeSpan.Zero);
    private readonly MutableTimeProvider _time = new(T0);
    private readonly string _dbName = Guid.NewGuid().ToString();

    [Fact]
    public async Task SaveChanges_NewList_SetsUpdatedAt()
    {
        var id = await SeedAsync();

        (await LoadAsync(id)).UpdatedAt.Should().Be(T0);
    }

    [Fact]
    public async Task SaveChanges_AddItem_BumpsTheList()
    {
        var id = await SeedAsync();
        _time.Now = T0.AddMinutes(5);

        await using (var db = NewContext())
        {
            var list = await db.ShoppingLists.Include(l => l.Items).SingleAsync(l => l.Id == id);
            list.AddItem(new Product("Milk"), 1, "l");
            await db.SaveChangesAsync();
        }

        (await LoadAsync(id)).UpdatedAt.Should().Be(T0.AddMinutes(5));
    }

    [Fact]
    public async Task SaveChanges_PurchaseAnItem_BumpsTheListEvenThoughOnlyTheItemChanged()
    {
        var id = await SeedAsync(l => l.AddItem(new Product("Milk"), 1, "l"));
        _time.Now = T0.AddHours(2);

        await using (var db = NewContext())
        {
            var list = await db.ShoppingLists.Include(l => l.Items).SingleAsync(l => l.Id == id);
            list.MarkItemPurchased(list.Items.Single().Id);
            await db.SaveChangesAsync();
        }

        (await LoadAsync(id)).UpdatedAt.Should().Be(T0.AddHours(2));
    }

    [Fact]
    public async Task SaveChanges_RemoveAnItem_BumpsTheList()
    {
        var id = await SeedAsync(l => l.AddItem(new Product("Milk"), 1, "l"));
        _time.Now = T0.AddHours(3);

        await using (var db = NewContext())
        {
            var list = await db.ShoppingLists.Include(l => l.Items).SingleAsync(l => l.Id == id);
            list.RemoveItem(list.Items.Single().Id);
            await db.SaveChangesAsync();
        }

        (await LoadAsync(id)).UpdatedAt.Should().Be(T0.AddHours(3));
    }

    [Fact]
    public async Task SaveChanges_WithNothingChanged_LeavesUpdatedAtAlone()
    {
        var id = await SeedAsync();
        _time.Now = T0.AddDays(1);

        await using (var db = NewContext())
        {
            await db.ShoppingLists.SingleAsync(l => l.Id == id);
            await db.SaveChangesAsync();
        }

        (await LoadAsync(id)).UpdatedAt.Should().Be(T0);
    }

    private RecipesDbContext NewContext() =>
        new(new DbContextOptionsBuilder<RecipesDbContext>().UseInMemoryDatabase(_dbName).Options,
            new NoOpDispatcher(),
            _time);

    private async Task<ShoppingListId> SeedAsync(Action<ShoppingList>? configure = null)
    {
        await using var db = NewContext();
        var list = new ShoppingList("Weekend");
        configure?.Invoke(list);
        db.ShoppingLists.Add(list);
        await db.SaveChangesAsync();
        return list.Id;
    }

    private async Task<ShoppingList> LoadAsync(ShoppingListId id)
    {
        await using var db = NewContext();
        return await db.ShoppingLists.AsNoTracking().SingleAsync(l => l.Id == id);
    }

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

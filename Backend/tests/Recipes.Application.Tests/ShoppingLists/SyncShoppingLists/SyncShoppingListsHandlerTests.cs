using FluentAssertions;
using Recipes.Application.Common;
using Recipes.Application.ShoppingLists.SyncShoppingLists;
using Recipes.Domain.Entities;
using Recipes.Domain.Primitives;
using Recipes.Domain.Repositories;

namespace Recipes.Application.Tests.ShoppingLists.SyncShoppingLists;

public sealed class SyncShoppingListsHandlerTests
{
    private static readonly DateTimeOffset Now = new(2026, 12, 7, 12, 0, 0, TimeSpan.Zero);
    private readonly HouseholdId _mine = HouseholdId.New();
    private readonly HouseholdId _theirs = HouseholdId.New();

    [Fact]
    public async Task Handle_NoParameters_ReturnsVisibleListsWithItemsAndLiveIds()
    {
        var weekend = new ShoppingList("Weekend", _mine);
        weekend.AddItem(new Product("Milk"), 2, "l");
        var foreign = new ShoppingList("Foreign", _theirs);
        var handler = CreateHandler([weekend, foreign], changed: [weekend, foreign]);

        var result = await handler.Handle(new SyncShoppingListsQuery(null, null), CancellationToken.None);

        result.IsError.Should().BeFalse();
        result.Value.ServerTime.Should().Be(Now);
        var list = result.Value.Items.Should().ContainSingle().Subject;
        list.Id.Should().Be(weekend.Id.Value);
        list.HouseholdId.Should().Be(_mine.Value);
        list.Items.Should().ContainSingle().Which.ProductName.Should().Be("Milk");
        result.Value.LiveIds.Should().Equal(weekend.Id.Value);
    }

    [Fact]
    public async Task Handle_IdsOnly_ReturnsOnlyRequestedVisibleLists()
    {
        var a = new ShoppingList("A", _mine);
        var b = new ShoppingList("B", _mine);
        var foreign = new ShoppingList("Foreign", _theirs);
        var handler = CreateHandler([a, b, foreign], changed: [a, b, foreign]);

        var result = await handler.Handle(
            new SyncShoppingListsQuery(null, [b.Id.Value, foreign.Id.Value]),
            CancellationToken.None);

        result.Value.Items.Select(i => i.Id).Should().Equal(b.Id.Value);
        result.Value.LiveIds.Should().BeEquivalentTo([a.Id.Value, b.Id.Value]);
    }

    [Fact]
    public async Task Handle_ChangedSinceAndIds_ReturnsUnionWithoutDuplicates()
    {
        var a = new ShoppingList("A", _mine);
        var b = new ShoppingList("B", _mine);
        var handler = CreateHandler([a, b], changed: [a]);

        var result = await handler.Handle(
            new SyncShoppingListsQuery(Now.AddDays(-1), [a.Id.Value, b.Id.Value]),
            CancellationToken.None);

        result.Value.Items.Select(i => i.Id).Should().BeEquivalentTo([a.Id.Value, b.Id.Value]);
    }

    [Fact]
    public async Task Validator_RejectsFutureWatermarkAndTooManyIds()
    {
        var validator = new SyncShoppingListsValidator(new FixedTimeProvider(Now));

        (await validator.ValidateAsync(new SyncShoppingListsQuery(Now.AddDays(1), null))).IsValid.Should().BeFalse();
        (await validator.ValidateAsync(new SyncShoppingListsQuery(
            null, Enumerable.Range(0, 201).Select(_ => Guid.NewGuid()).ToList()))).IsValid.Should().BeFalse();
        (await validator.ValidateAsync(new SyncShoppingListsQuery(Now.AddHours(-1), [Guid.NewGuid()]))).IsValid.Should().BeTrue();
    }

    private SyncShoppingListsHandler CreateHandler(IReadOnlyList<ShoppingList> all, IReadOnlyList<ShoppingList> changed) =>
        new(new FakeSyncReader(all, changed), new FakeCurrentUser([_mine]), new FixedTimeProvider(Now));

    private sealed class FakeSyncReader(IReadOnlyList<ShoppingList> all, IReadOnlyList<ShoppingList> changed) : IShoppingListSyncReader
    {
        public Task<IReadOnlyList<ShoppingListSyncIndexEntry>> GetSyncIndexAsync(CancellationToken cancellationToken = default)
            => Task.FromResult<IReadOnlyList<ShoppingListSyncIndexEntry>>(
                all.Select(l => new ShoppingListSyncIndexEntry(l.Id, l.HouseholdId)).ToList());

        public Task<IReadOnlyList<ShoppingList>> GetChangedWithItemsAsync(DateTimeOffset? changedSince, CancellationToken cancellationToken = default)
            => Task.FromResult(changed);

        public Task<IReadOnlyList<ShoppingList>> GetByIdsWithItemsAsync(IReadOnlyCollection<ShoppingListId> ids, CancellationToken cancellationToken = default)
            => Task.FromResult<IReadOnlyList<ShoppingList>>(all.Where(l => ids.Contains(l.Id)).ToList());

        public Task<bool> ItemIdUsedByOtherListAsync(ShoppingListItemId id, ShoppingListId listId, CancellationToken cancellationToken = default)
            => Task.FromResult(false);

        public Task<ShoppingListSyncIndexEntry?> FindAsync(ShoppingListId id, CancellationToken cancellationToken = default)
            => Task.FromResult(all.Where(l => l.Id == id).Select(l => new ShoppingListSyncIndexEntry(l.Id, l.HouseholdId)).FirstOrDefault());
    }

    private sealed class FakeCurrentUser(IReadOnlyList<HouseholdId> households) : ICurrentUser
    {
        public UserId UserId { get; } = UserId.New();
        public Task<IReadOnlyList<HouseholdId>> GetHouseholdIdsAsync(CancellationToken ct) => Task.FromResult(households);
        public void InvalidateHouseholdCache() { }
    }

    private sealed class FixedTimeProvider(DateTimeOffset now) : TimeProvider
    {
        public override DateTimeOffset GetUtcNow() => now;
    }
}

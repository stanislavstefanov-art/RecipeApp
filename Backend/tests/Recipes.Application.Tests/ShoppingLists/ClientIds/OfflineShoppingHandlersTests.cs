using FluentAssertions;
using Recipes.Application.Common;
using Recipes.Application.ShoppingLists.AddManualItemToShoppingList;
using Recipes.Application.ShoppingLists.CreateShoppingList;
using Recipes.Domain.Entities;
using Recipes.Domain.Primitives;
using Recipes.Domain.Repositories;

namespace Recipes.Application.Tests.ShoppingLists.ClientIds;

public sealed class OfflineShoppingHandlersTests
{
    private readonly HouseholdId _mine = HouseholdId.New();
    private readonly HouseholdId _theirs = HouseholdId.New();
    private readonly FakeRepo _repo = new();
    private readonly FakeProducts _products = new();

    private CreateShoppingListHandler Create() => new(_repo, _repo, new FakeCurrentUser([_mine]));
    private AddManualItemToShoppingListHandler AddItem() => new(_repo, _products, _repo, new FakeCurrentUser([_mine]));

    [Fact]
    public async Task Create_WithClientId_UsesIt()
    {
        var id = Guid.NewGuid();

        var result = await Create().Handle(new CreateShoppingListCommand("Weekend", _mine.Value, id), CancellationToken.None);

        result.IsError.Should().BeFalse();
        result.Value.Id.Should().Be(id);
        _repo.Lists.Should().ContainSingle().Which.Id.Value.Should().Be(id);
    }

    [Fact]
    public async Task Create_ReplayedWithSameClientId_IsANoOp()
    {
        var id = Guid.NewGuid();
        var command = new CreateShoppingListCommand("Weekend", _mine.Value, id);

        await Create().Handle(command, CancellationToken.None);
        var again = await Create().Handle(command, CancellationToken.None);

        again.IsError.Should().BeFalse();
        again.Value.Id.Should().Be(id);
        _repo.Lists.Should().ContainSingle();
    }

    [Fact]
    public async Task Create_ClientIdBelongingToAnotherHousehold_IsAConflict()
    {
        var id = Guid.NewGuid();
        _repo.Lists.Add(new ShoppingList("Theirs", _theirs, ShoppingListId.From(id)));

        var result = await Create().Handle(new CreateShoppingListCommand("Mine", _mine.Value, id), CancellationToken.None);

        result.IsError.Should().BeTrue();
        result.FirstError.Code.Should().Be("ShoppingList.IdInUse");
    }

    [Fact]
    public async Task Create_WithoutClientId_StillWorks()
    {
        var result = await Create().Handle(new CreateShoppingListCommand("Weekend", _mine.Value), CancellationToken.None);

        result.IsError.Should().BeFalse();
        result.Value.Id.Should().NotBe(Guid.Empty);
    }

    [Fact]
    public async Task AddManualItem_WithClientId_UsesItAndReplayDoesNotDuplicate()
    {
        var list = new ShoppingList("Weekend", _mine);
        _repo.Lists.Add(list);
        var itemId = Guid.NewGuid();
        var command = new AddManualItemToShoppingListCommand(list.Id.Value, "Milk", 2, "l", itemId);

        await AddItem().Handle(command, CancellationToken.None);
        var again = await AddItem().Handle(command, CancellationToken.None);

        again.IsError.Should().BeFalse();
        var item = list.Items.Should().ContainSingle().Subject;
        item.Id.Value.Should().Be(itemId);
        item.Quantity.Should().Be(2);
    }

    [Fact]
    public async Task AddManualItem_ClientIdUsedByAnotherList_IsAConflict()
    {
        var list = new ShoppingList("Weekend", _mine);
        _repo.Lists.Add(list);
        _repo.ItemIdTaken = true;

        var result = await AddItem().Handle(
            new AddManualItemToShoppingListCommand(list.Id.Value, "Milk", 1, "l", Guid.NewGuid()),
            CancellationToken.None);

        result.IsError.Should().BeTrue();
        result.FirstError.Code.Should().Be("ShoppingListItem.IdInUse");
        list.Items.Should().BeEmpty();
    }

    private sealed class FakeRepo : IShoppingListRepository, IShoppingListSyncReader
    {
        public List<ShoppingList> Lists { get; } = [];
        public bool ItemIdTaken { get; set; }

        public Task<ShoppingList?> GetByIdAsync(ShoppingListId id, CancellationToken cancellationToken = default)
            => Task.FromResult(Lists.SingleOrDefault(x => x.Id == id));
        public Task AddAsync(ShoppingList shoppingList, CancellationToken cancellationToken = default)
        {
            Lists.Add(shoppingList);
            return Task.CompletedTask;
        }
        public Task<IReadOnlyList<ShoppingList>> GetAllAsync(CancellationToken cancellationToken = default)
            => Task.FromResult<IReadOnlyList<ShoppingList>>(Lists);
        public Task<IReadOnlyList<ShoppingList>> GetByHouseholdIdsAsync(IReadOnlyList<HouseholdId> householdIds, CancellationToken cancellationToken = default)
            => Task.FromResult<IReadOnlyList<ShoppingList>>(Lists);
        public void Remove(ShoppingList shoppingList) => Lists.Remove(shoppingList);
        public void RemoveRange(IEnumerable<ShoppingList> shoppingLists) => Lists.RemoveAll(shoppingLists.Contains);
        public Task SaveChangesAsync(CancellationToken cancellationToken = default) => Task.CompletedTask;

        public Task<IReadOnlyList<ShoppingListSyncIndexEntry>> GetSyncIndexAsync(CancellationToken cancellationToken = default)
            => Task.FromResult<IReadOnlyList<ShoppingListSyncIndexEntry>>([]);
        public Task<IReadOnlyList<ShoppingList>> GetChangedWithItemsAsync(DateTimeOffset? changedSince, CancellationToken cancellationToken = default)
            => Task.FromResult<IReadOnlyList<ShoppingList>>([]);
        public Task<IReadOnlyList<ShoppingList>> GetByIdsWithItemsAsync(IReadOnlyCollection<ShoppingListId> ids, CancellationToken cancellationToken = default)
            => Task.FromResult<IReadOnlyList<ShoppingList>>([]);
        public Task<bool> ItemIdUsedByOtherListAsync(ShoppingListItemId id, ShoppingListId listId, CancellationToken cancellationToken = default)
            => Task.FromResult(ItemIdTaken);
        public Task<ShoppingListSyncIndexEntry?> FindAsync(ShoppingListId id, CancellationToken cancellationToken = default)
            => Task.FromResult(Lists.Where(l => l.Id == id).Select(l => new ShoppingListSyncIndexEntry(l.Id, l.HouseholdId)).FirstOrDefault());
    }

    private sealed class FakeProducts : IProductRepository
    {
        private readonly List<Product> _all = [];
        public Task<Product?> GetByIdAsync(ProductId id, CancellationToken cancellationToken = default)
            => Task.FromResult(_all.SingleOrDefault(p => p.Id == id));
        public Task<Product?> GetByNameAsync(string name, CancellationToken cancellationToken = default)
            => Task.FromResult(_all.FirstOrDefault(p => string.Equals(p.Name, name, StringComparison.OrdinalIgnoreCase)));
        public Task AddAsync(Product product, CancellationToken cancellationToken = default)
        {
            _all.Add(product);
            return Task.CompletedTask;
        }
        public Task<IReadOnlyList<Product>> GetAllAsync(CancellationToken cancellationToken = default)
            => Task.FromResult<IReadOnlyList<Product>>(_all);
        public Task SaveChangesAsync(CancellationToken cancellationToken = default) => Task.CompletedTask;
    }

    private sealed class FakeCurrentUser(IReadOnlyList<HouseholdId> households) : ICurrentUser
    {
        public UserId UserId { get; } = UserId.New();
        public Task<IReadOnlyList<HouseholdId>> GetHouseholdIdsAsync(CancellationToken ct) => Task.FromResult(households);
        public void InvalidateHouseholdCache() { }
    }
}

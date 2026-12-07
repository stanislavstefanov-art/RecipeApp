using FluentAssertions;
using Recipes.Application.Common;
using Recipes.Application.Expenses.CreateExpense;
using Recipes.Application.Expenses.DeleteExpense;
using Recipes.Application.Expenses.SyncExpenses;
using Recipes.Application.ShoppingLists.PurchaseShoppingListItem;
using Recipes.Domain.Entities;
using Recipes.Domain.Enums;
using Recipes.Domain.Primitives;
using Recipes.Domain.Repositories;

namespace Recipes.Application.Tests.Expenses;

public sealed class ExpenseOfflineTests
{
    private static readonly DateTimeOffset Now = new(2026, 12, 7, 12, 0, 0, TimeSpan.Zero);
    private static readonly DateOnly Day = new(2026, 12, 6);
    private readonly HouseholdId _mine = HouseholdId.New();
    private readonly HouseholdId _theirs = HouseholdId.New();
    private readonly FakeExpenses _expenses = new();

    private Expense NewExpense(HouseholdId? household = null, ExpenseId? id = null, decimal amount = 10m) =>
        new(amount, "EUR", Day, ExpenseCategory.Food, "Groceries", ExpenseSourceType.Manual, null, household ?? _mine, id);

    private CreateExpenseHandler Create() => new(_expenses, new FakeUser([_mine]));

    // ---- create with a client id

    [Fact]
    public async Task Create_WithClientId_UsesIt_AndAReplayIsANoOp()
    {
        var id = Guid.NewGuid();
        var command = new CreateExpenseCommand(12.5m, "eur", Day, 1, "Milk", 1, null, _mine.Value, null, id);

        var first = await Create().Handle(command, CancellationToken.None);
        var again = await Create().Handle(command, CancellationToken.None);

        first.IsError.Should().BeFalse();
        again.IsError.Should().BeFalse();
        again.Value.Id.Should().Be(id);
        _expenses.All.Should().ContainSingle().Which.Id.Value.Should().Be(id);
    }

    [Fact]
    public async Task Create_ClientIdOfAnotherHouseholdsExpense_IsAConflict()
    {
        var id = ExpenseId.New();
        _expenses.All.Add(NewExpense(_theirs, id));

        var result = await Create().Handle(
            new CreateExpenseCommand(5m, "EUR", Day, 1, null, 1, null, _mine.Value, null, id.Value), CancellationToken.None);

        result.IsError.Should().BeTrue();
        result.FirstError.Code.Should().Be("Expense.IdInUse");
    }

    [Fact]
    public async Task Create_WithoutClientId_StillWorks_AndRecordsWhenItWasCreated()
    {
        var before = DateTimeOffset.UtcNow.AddSeconds(-1);

        var result = await Create().Handle(
            new CreateExpenseCommand(5m, "EUR", Day, 1, null, 1, null, _mine.Value), CancellationToken.None);

        result.IsError.Should().BeFalse();
        _expenses.All.Single().CreatedAt.Should().BeAfter(before);
    }

    // ---- delete authorization

    [Fact]
    public async Task Delete_AnExpenseOfMyHousehold_Works()
    {
        var expense = NewExpense(_mine);
        _expenses.All.Add(expense);

        var result = await new DeleteExpenseHandler(_expenses, new FakeUser([_mine])).Handle(
            new DeleteExpenseCommand(expense.Id.Value), CancellationToken.None);

        result.IsError.Should().BeFalse();
        _expenses.All.Should().BeEmpty();
    }

    [Fact]
    public async Task Delete_AnotherHouseholdsExpense_LooksLikeItDoesNotExist_AndIsNotDeleted()
    {
        var expense = NewExpense(_theirs);
        _expenses.All.Add(expense);

        var result = await new DeleteExpenseHandler(_expenses, new FakeUser([_mine])).Handle(
            new DeleteExpenseCommand(expense.Id.Value), CancellationToken.None);

        result.IsError.Should().BeTrue();
        result.FirstError.Code.Should().Be("Expense.NotFound");
        _expenses.All.Should().ContainSingle();
    }

    // ---- sync

    [Fact]
    public async Task Sync_ReturnsOnlyMyHouseholdsExpenses_AndLiveIds()
    {
        var mine = NewExpense(_mine);
        _expenses.All.AddRange([mine, NewExpense(_theirs)]);

        var result = await SyncHandler().Handle(new SyncExpensesQuery(null, null), CancellationToken.None);

        result.Value.ServerTime.Should().Be(Now);
        var item = result.Value.Items.Should().ContainSingle().Subject;
        item.Id.Should().Be(mine.Id.Value);
        item.Amount.Should().Be(10m);
        item.Currency.Should().Be("EUR");
        item.HouseholdId.Should().Be(_mine.Value);
        result.Value.LiveIds.Should().Equal(mine.Id.Value);
    }

    [Fact]
    public async Task Sync_ChangedSinceAndIds_AreAUnion_IdsOnlyReturnsJustThose_AndOthersIdsReturnNothing()
    {
        var old = NewExpense(_mine);
        var fresh = NewExpense(_mine);
        var theirs = NewExpense(_theirs);
        _expenses.All.AddRange([old, fresh, theirs]);
        _expenses.CreatedAfterTakesOnly = [fresh];

        var union = await SyncHandler().Handle(new SyncExpensesQuery(Now.AddDays(-1), [old.Id.Value]), CancellationToken.None);
        union.Value.Items.Select(i => i.Id).Should().BeEquivalentTo([old.Id.Value, fresh.Id.Value]);

        var idsOnly = await SyncHandler().Handle(new SyncExpensesQuery(null, [old.Id.Value, theirs.Id.Value]), CancellationToken.None);
        idsOnly.Value.Items.Select(i => i.Id).Should().Equal(old.Id.Value);

        var foreignOnly = await SyncHandler().Handle(new SyncExpensesQuery(null, [theirs.Id.Value]), CancellationToken.None);
        foreignOnly.Value.Items.Should().BeEmpty();
    }

    [Fact]
    public async Task SyncValidator_RejectsFutureWatermarkAndTooManyIds()
    {
        var validator = new SyncExpensesValidator(new FixedTime());

        (await validator.ValidateAsync(new SyncExpensesQuery(Now.AddDays(1), null))).IsValid.Should().BeFalse();
        (await validator.ValidateAsync(new SyncExpensesQuery(null, Enumerable.Range(0, 201).Select(_ => Guid.NewGuid()).ToList()))).IsValid.Should().BeFalse();
        (await validator.ValidateAsync(new SyncExpensesQuery(Now.AddHours(-1), [Guid.NewGuid()]))).IsValid.Should().BeTrue();
    }

    // ---- purchase with expense, replayed

    [Fact]
    public async Task PurchaseWithExpense_ReplayedWithTheSameExpenseId_RecordsTheExpenseOnce()
    {
        var list = new ShoppingList("Weekend", _mine);
        list.AddItem(new Product("Milk"), 1, "l");
        var itemId = list.Items.Single().Id;
        var shopping = new FakeShopping(list);
        var expenseId = Guid.NewGuid();
        var command = new PurchaseShoppingListItemCommand(list.Id.Value, itemId.Value, 3.2m, "EUR", Day, null, expenseId);
        var handler = new PurchaseShoppingListItemHandler(shopping, _expenses, new FakeUser([_mine]));

        await handler.Handle(command, CancellationToken.None);
        var again = await handler.Handle(command, CancellationToken.None);

        again.IsError.Should().BeFalse();
        list.Items.Single().IsPurchased.Should().BeTrue();
        _expenses.All.Should().ContainSingle().Which.Id.Value.Should().Be(expenseId);
    }

    private SyncExpensesHandler SyncHandler() => new(_expenses, new FakeUser([_mine]), new FixedTime());

    private sealed class FakeExpenses : IExpenseRepository, IExpenseSyncReader
    {
        public List<Expense> All { get; } = [];

        /// <summary>When set, "created after" returns just these (the fake has no real timestamps to compare).</summary>
        public IReadOnlyList<Expense>? CreatedAfterTakesOnly { get; set; }

        public Task<Expense?> GetByIdAsync(ExpenseId id, CancellationToken cancellationToken = default) => Task.FromResult(All.FirstOrDefault(e => e.Id == id));
        public Task AddAsync(Expense expense, CancellationToken cancellationToken = default)
        {
            All.Add(expense);
            return Task.CompletedTask;
        }
        public Task<IReadOnlyList<Expense>> GetAllAsync(CancellationToken cancellationToken = default) => Task.FromResult<IReadOnlyList<Expense>>(All);
        public Task<IReadOnlyList<Expense>> GetByHouseholdIdsAsync(IReadOnlyList<HouseholdId> householdIds, CancellationToken cancellationToken = default)
            => Task.FromResult<IReadOnlyList<Expense>>(All);
        public Task<IReadOnlyList<Expense>> GetByMonthAsync(int year, int month, CancellationToken cancellationToken = default) => Task.FromResult<IReadOnlyList<Expense>>(All);
        public Task<IReadOnlyList<Expense>> GetByMonthAndHouseholdIdsAsync(int year, int month, IReadOnlyList<HouseholdId> householdIds, CancellationToken cancellationToken = default)
            => Task.FromResult<IReadOnlyList<Expense>>(All);
        public void Remove(Expense expense) => All.Remove(expense);
        public void RemoveRange(IEnumerable<Expense> expenses) => All.RemoveAll(expenses.Contains);
        public Task SaveChangesAsync(CancellationToken cancellationToken = default) => Task.CompletedTask;

        public Task<IReadOnlyList<ExpenseSyncIndexEntry>> GetIndexAsync(CancellationToken cancellationToken = default)
            => Task.FromResult<IReadOnlyList<ExpenseSyncIndexEntry>>(All.Select(e => new ExpenseSyncIndexEntry(e.Id, e.HouseholdId)).ToList());

        public Task<IReadOnlyList<Expense>> GetWithItemsAsync(DateTimeOffset? createdAfter, IReadOnlyCollection<ExpenseId>? ids, CancellationToken cancellationToken = default)
        {
            IEnumerable<Expense> rows = All;
            if (createdAfter is not null || ids is { Count: > 0 })
            {
                rows = All.Where(e =>
                    (createdAfter is not null && (CreatedAfterTakesOnly?.Contains(e) ?? true)) ||
                    (ids is not null && ids.Contains(e.Id)));
            }
            return Task.FromResult<IReadOnlyList<Expense>>(rows.ToList());
        }
    }

    private sealed class FakeShopping(ShoppingList list) : IShoppingListRepository
    {
        public Task<ShoppingList?> GetByIdAsync(ShoppingListId id, CancellationToken cancellationToken = default) => Task.FromResult<ShoppingList?>(list);
        public Task AddAsync(ShoppingList shoppingList, CancellationToken cancellationToken = default) => Task.CompletedTask;
        public Task<IReadOnlyList<ShoppingList>> GetAllAsync(CancellationToken cancellationToken = default) => Task.FromResult<IReadOnlyList<ShoppingList>>([list]);
        public Task<IReadOnlyList<ShoppingList>> GetByHouseholdIdsAsync(IReadOnlyList<HouseholdId> householdIds, CancellationToken cancellationToken = default) => Task.FromResult<IReadOnlyList<ShoppingList>>([list]);
        public void Remove(ShoppingList shoppingList) { }
        public void RemoveRange(IEnumerable<ShoppingList> shoppingLists) { }
        public Task SaveChangesAsync(CancellationToken cancellationToken = default) => Task.CompletedTask;
    }

    private sealed class FakeUser(IReadOnlyList<HouseholdId> households) : ICurrentUser
    {
        public UserId UserId { get; } = UserId.New();
        public Task<IReadOnlyList<HouseholdId>> GetHouseholdIdsAsync(CancellationToken ct) => Task.FromResult(households);
        public void InvalidateHouseholdCache() { }
    }

    private sealed class FixedTime : TimeProvider
    {
        public override DateTimeOffset GetUtcNow() => Now;
    }
}

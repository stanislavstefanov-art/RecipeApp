using FluentAssertions;
using Microsoft.EntityFrameworkCore;
using Recipes.Application.Abstractions;
using Recipes.Domain.Events;
using Recipes.Infrastructure.Persistence;

namespace Recipes.Application.Tests.Idempotency;

public sealed class IdempotencyStoreTests
{
    private static readonly DateTimeOffset T0 = new(2026, 12, 1, 10, 0, 0, TimeSpan.Zero);
    private readonly MutableTimeProvider _time = new(T0);
    private readonly string _dbName = Guid.NewGuid().ToString();
    private readonly Guid _user = Guid.NewGuid();

    private static IdempotentResponse Response(string path = "/api/recipes/1/steps/2/move") =>
        new("POST", path, 204, null, null);

    [Fact]
    public async Task Find_UnknownKey_ReturnsNull()
    {
        var store = NewStore();

        (await store.FindAsync(_user, "k1", default)).Should().BeNull();
    }

    [Fact]
    public async Task Save_ThenFind_ReturnsTheStoredResponse()
    {
        await NewStore().SaveAsync(_user, "k1", new IdempotentResponse("POST", "/p", 201, "application/json", "{\"id\":1}"), default);

        var found = await NewStore().FindAsync(_user, "k1", default);

        found.Should().Be(new IdempotentResponse("POST", "/p", 201, "application/json", "{\"id\":1}"));
    }

    [Fact]
    public async Task Find_SameKeyForAnotherUser_ReturnsNull()
    {
        await NewStore().SaveAsync(_user, "k1", Response(), default);

        (await NewStore().FindAsync(Guid.NewGuid(), "k1", default)).Should().BeNull();
    }

    [Fact]
    public async Task Save_SameKeyTwice_KeepsTheFirstAndDoesNotThrow()
    {
        await NewStore().SaveAsync(_user, "k1", new IdempotentResponse("POST", "/a", 204, null, null), default);

        var act = () => NewStore().SaveAsync(_user, "k1", new IdempotentResponse("POST", "/b", 204, null, null), default);

        await act.Should().NotThrowAsync();
        (await NewStore().FindAsync(_user, "k1", default))!.Path.Should().Be("/a");
    }

    [Fact]
    public async Task Save_PurgesRecordsOlderThanThirtyDays()
    {
        await NewStore().SaveAsync(_user, "old", Response(), default);
        _time.Now = T0.AddDays(31);

        await NewStore().SaveAsync(_user, "new", Response(), default);

        (await NewStore().FindAsync(_user, "old", default)).Should().BeNull();
        (await NewStore().FindAsync(_user, "new", default)).Should().NotBeNull();
    }

    [Fact]
    public async Task Save_KeepsRecordsYoungerThanThirtyDays()
    {
        await NewStore().SaveAsync(_user, "recent", Response(), default);
        _time.Now = T0.AddDays(29);

        await NewStore().SaveAsync(_user, "new", Response(), default);

        (await NewStore().FindAsync(_user, "recent", default)).Should().NotBeNull();
    }

    private IdempotencyStore NewStore() => new(NewContext(), _time);

    private RecipesDbContext NewContext() =>
        new(new DbContextOptionsBuilder<RecipesDbContext>().UseInMemoryDatabase(_dbName).Options,
            new NoOpDispatcher(),
            _time);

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

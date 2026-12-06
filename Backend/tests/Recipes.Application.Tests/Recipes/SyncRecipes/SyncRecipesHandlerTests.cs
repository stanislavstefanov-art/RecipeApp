using FluentAssertions;
using Recipes.Application.Common;
using Recipes.Application.Recipes.SyncRecipes;
using Recipes.Domain.Entities;
using Recipes.Domain.Primitives;
using Recipes.Domain.Repositories;

namespace Recipes.Application.Tests.Recipes.SyncRecipes;

public sealed class SyncRecipesHandlerTests
{
    private static readonly DateTimeOffset Now = new(2026, 12, 6, 12, 0, 0, TimeSpan.Zero);
    private readonly HouseholdId _mine = HouseholdId.New();
    private readonly HouseholdId _theirs = HouseholdId.New();

    [Fact]
    public async Task Handle_NoParameters_ReturnsVisibleRecipesAndLiveIds()
    {
        var soup = new Recipe("Soup", _mine);
        var foreign = new Recipe("Foreign", _theirs);
        var handler = CreateHandler([soup, foreign], changed: [soup, foreign]);

        var result = await handler.Handle(new SyncRecipesQuery(null, null), CancellationToken.None);

        result.IsError.Should().BeFalse();
        result.Value.ServerTime.Should().Be(Now);
        result.Value.Items.Select(i => i.Id).Should().Equal(soup.Id.Value);
        result.Value.LiveIds.Should().Equal(soup.Id.Value);
    }

    [Fact]
    public async Task Handle_IdsOnly_ReturnsOnlyRequestedVisibleRecipes()
    {
        var soup = new Recipe("Soup", _mine);
        var salad = new Recipe("Salad", _mine);
        var foreign = new Recipe("Foreign", _theirs);
        var handler = CreateHandler([soup, salad, foreign], changed: [soup, salad, foreign]);

        var result = await handler.Handle(
            new SyncRecipesQuery(null, [salad.Id.Value, foreign.Id.Value]),
            CancellationToken.None);

        result.Value.Items.Select(i => i.Id).Should().Equal(salad.Id.Value);
        result.Value.LiveIds.Should().BeEquivalentTo([soup.Id.Value, salad.Id.Value]);
    }

    [Fact]
    public async Task Handle_ChangedSinceAndIds_ReturnsUnionWithoutDuplicates()
    {
        var soup = new Recipe("Soup", _mine);
        var salad = new Recipe("Salad", _mine);
        var handler = CreateHandler([soup, salad], changed: [soup]);

        var result = await handler.Handle(
            new SyncRecipesQuery(Now.AddDays(-1), [soup.Id.Value, salad.Id.Value]),
            CancellationToken.None);

        result.Value.Items.Select(i => i.Id).Should().BeEquivalentTo([soup.Id.Value, salad.Id.Value]);
    }

    private SyncRecipesHandler CreateHandler(IReadOnlyList<Recipe> all, IReadOnlyList<Recipe> changed) =>
        new(new FakeSyncReader(all, changed), new FakeCurrentUser([_mine]), new FixedTimeProvider(Now));

    private sealed class FakeSyncReader(IReadOnlyList<Recipe> all, IReadOnlyList<Recipe> changed) : IRecipeSyncReader
    {
        public Task<IReadOnlyList<RecipeSyncIndexEntry>> GetSyncIndexAsync(CancellationToken cancellationToken = default)
            => Task.FromResult<IReadOnlyList<RecipeSyncIndexEntry>>(
                all.Select(r => new RecipeSyncIndexEntry(r.Id, r.HouseholdId)).ToList());

        public Task<IReadOnlyList<Recipe>> GetChangedWithDetailsAsync(DateTimeOffset? changedSince, CancellationToken cancellationToken = default)
            => Task.FromResult(changed);

        public Task<IReadOnlyList<Recipe>> GetByIdsWithDetailsAsync(IReadOnlyCollection<RecipeId> ids, CancellationToken cancellationToken = default)
            => Task.FromResult<IReadOnlyList<Recipe>>(all.Where(r => ids.Contains(r.Id)).ToList());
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

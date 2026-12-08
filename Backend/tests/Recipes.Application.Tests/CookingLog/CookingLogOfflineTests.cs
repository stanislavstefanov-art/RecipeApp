using FluentAssertions;
using Recipes.Application.Common;
using Recipes.Application.CookingLog.ExportLifeStyleBuddy;
using Recipes.Application.CookingLog.LogCookingEntry;
using Recipes.Application.CookingLog.SyncCookingLog;
using Recipes.Application.Tests.Support;
using Recipes.Domain.Entities;
using Recipes.Domain.Primitives;
using Recipes.Domain.Repositories;

namespace Recipes.Application.Tests.CookingLog;

public sealed class CookingLogOfflineTests
{
    private static readonly DateTimeOffset Now = new(2026, 12, 7, 12, 0, 0, TimeSpan.Zero);
    private readonly HouseholdId _household = HouseholdId.New();
    private readonly UserId _me = UserId.New();
    private readonly Recipe _soup;
    private readonly FakeLog _log = new();
    private readonly FakeCurrentUser _user;

    public CookingLogOfflineTests()
    {
        _soup = new Recipe("Soup", _household);
        _user = new FakeCurrentUser(_me, [_household]);
    }

    private LogCookingEntryCommandHandler LogHandler() =>
        new(new InMemoryRecipeRepository(_soup), _log, new NoPersons(), _user);

    private CookingLogEntry Entry(UserId? user = null, DateOnly? on = null, int servings = 2, Recipe? recipe = null, CookingLogEntryId? id = null, DateTimeOffset? at = null) =>
        new((recipe ?? _soup).Id, user ?? _me, _household, on ?? new DateOnly(2026, 12, 1), servings, null, at ?? Now, null, id);

    // ---- logging with a client id

    [Fact]
    public async Task Log_WithClientId_UsesIt()
    {
        var id = Guid.NewGuid();

        var result = await LogHandler().Handle(
            new LogCookingEntryCommand(_soup.Id.Value, new DateOnly(2026, 12, 7), 3, "good", null, id), CancellationToken.None);

        result.IsError.Should().BeFalse();
        result.Value.Id.Should().Be(id);
        _log.Entries.Should().ContainSingle().Which.Id.Value.Should().Be(id);
    }

    [Fact]
    public async Task Log_ReplayedWithSameClientId_ReturnsTheSameEntryWithoutAddingAnother()
    {
        var command = new LogCookingEntryCommand(_soup.Id.Value, new DateOnly(2026, 12, 7), 3, null, null, Guid.NewGuid());

        await LogHandler().Handle(command, CancellationToken.None);
        var again = await LogHandler().Handle(command, CancellationToken.None);

        again.IsError.Should().BeFalse();
        again.Value.Id.Should().Be(command.Id!.Value);
        _log.Entries.Should().ContainSingle();
    }

    [Fact]
    public async Task Log_ClientIdOfSomeoneElsesEntry_IsAConflict()
    {
        var id = CookingLogEntryId.New();
        _log.Entries.Add(Entry(user: UserId.New(), id: id));

        var result = await LogHandler().Handle(
            new LogCookingEntryCommand(_soup.Id.Value, new DateOnly(2026, 12, 7), 2, null, null, id.Value), CancellationToken.None);

        result.IsError.Should().BeTrue();
        result.FirstError.Code.Should().Be("CookingLogEntry.IdInUse");
    }

    [Fact]
    public void Validator_AllowsTomorrowInUtcForPhonesPastMidnight_ButNotLater()
    {
        var validator = new LogCookingEntryCommandValidator();
        var today = DateOnly.FromDateTime(DateTime.UtcNow);

        validator.Validate(new LogCookingEntryCommand(Guid.NewGuid(), today.AddDays(1), 2, null)).IsValid.Should().BeTrue();
        validator.Validate(new LogCookingEntryCommand(Guid.NewGuid(), today.AddDays(2), 2, null)).IsValid.Should().BeFalse();
        validator.Validate(new LogCookingEntryCommand(Guid.NewGuid(), today, 2, null, null, Guid.Empty)).IsValid.Should().BeFalse();
    }

    // ---- sync

    [Fact]
    public async Task Sync_ReturnsOnlyMyEntriesAndTheirLiveIds()
    {
        var mine = Entry();
        _log.Entries.Add(mine);
        _log.Entries.Add(Entry(user: UserId.New()));

        var result = await SyncHandler().Handle(new SyncCookingLogQuery(null, null), CancellationToken.None);

        result.Value.ServerTime.Should().Be(Now);
        var item = result.Value.Items.Should().ContainSingle().Subject;
        item.Id.Should().Be(mine.Id.Value);
        item.RecipeName.Should().Be("Soup");
        result.Value.LiveIds.Should().Equal(mine.Id.Value);
    }

    [Fact]
    public async Task Sync_ReturnsWhoPreparedEachEntry()
    {
        var elena = PersonId.New();
        var milo = PersonId.New();
        _log.Entries.Add(new CookingLogEntry(_soup.Id, _me, _household, new DateOnly(2026, 12, 1), 2, null, Now, [elena, milo]));
        _log.Entries.Add(Entry());

        var result = await SyncHandler().Handle(new SyncCookingLogQuery(null, null), CancellationToken.None);

        result.Value.Items[0].PreparedByPersonIds.Should().Equal(elena.Value, milo.Value);
        result.Value.Items[1].PreparedByPersonIds.Should().BeEmpty();
    }

    [Fact]
    public async Task Sync_ChangedSince_ReturnsOnlyNewerEntries_AndIdsAddAMissedOne()
    {
        var old = Entry(at: Now.AddDays(-5));
        var fresh = Entry(at: Now.AddHours(-1));
        _log.Entries.AddRange([old, fresh]);

        var since = await SyncHandler().Handle(new SyncCookingLogQuery(Now.AddDays(-1), null), CancellationToken.None);
        since.Value.Items.Select(i => i.Id).Should().Equal(fresh.Id.Value);
        since.Value.LiveIds.Should().BeEquivalentTo([old.Id.Value, fresh.Id.Value]);

        var union = await SyncHandler().Handle(new SyncCookingLogQuery(Now.AddDays(-1), [old.Id.Value]), CancellationToken.None);
        union.Value.Items.Select(i => i.Id).Should().BeEquivalentTo([old.Id.Value, fresh.Id.Value]);

        var idsOnly = await SyncHandler().Handle(new SyncCookingLogQuery(null, [old.Id.Value, Guid.NewGuid()]), CancellationToken.None);
        idsOnly.Value.Items.Select(i => i.Id).Should().Equal(old.Id.Value);
    }

    [Fact]
    public async Task Sync_IdsOfSomeoneElsesEntriesReturnNothing()
    {
        var theirs = Entry(user: UserId.New());
        _log.Entries.Add(theirs);

        var result = await SyncHandler().Handle(new SyncCookingLogQuery(null, [theirs.Id.Value]), CancellationToken.None);

        result.Value.Items.Should().BeEmpty();
        result.Value.LiveIds.Should().BeEmpty();
    }

    [Fact]
    public async Task SyncValidator_RejectsFutureWatermarkAndTooManyIds()
    {
        var validator = new SyncCookingLogValidator(new FixedTime(Now));

        (await validator.ValidateAsync(new SyncCookingLogQuery(Now.AddDays(1), null))).IsValid.Should().BeFalse();
        (await validator.ValidateAsync(new SyncCookingLogQuery(null, Enumerable.Range(0, 201).Select(_ => Guid.NewGuid()).ToList()))).IsValid.Should().BeFalse();
        (await validator.ValidateAsync(new SyncCookingLogQuery(Now.AddHours(-1), [Guid.NewGuid()]))).IsValid.Should().BeTrue();
    }

    // ---- LifeStyleBuddy export

    [Fact]
    public async Task Export_MapsEachEntryToTheExchangeFormat()
    {
        _log.Entries.Add(Entry(on: new DateOnly(2026, 6, 1), servings: 4));

        var result = await ExportHandler().Handle(new ExportLifeStyleBuddyQuery(null, null), CancellationToken.None);

        var e = result.Value.Should().ContainSingle().Subject;
        e.Timestamp.Should().Be("2026-06-01T12:00:00.000Z");
        e.Category.Should().Be("cooking");
        e.Attribute.Should().Be("INT");
        e.Title.Should().Be("Soup");
        e.Attributes.Should().BeEquivalentTo(new Dictionary<string, object> { ["servings"] = 4 });
    }

    [Fact]
    public async Task Export_FiltersByDateRange_OrdersByDate_AndOnlyContainsMyEntries()
    {
        _log.Entries.AddRange([
            Entry(on: new DateOnly(2026, 6, 10)),
            Entry(on: new DateOnly(2026, 6, 1)),
            Entry(on: new DateOnly(2026, 7, 1)),
            Entry(user: UserId.New(), on: new DateOnly(2026, 6, 5)),
        ]);

        var result = await ExportHandler().Handle(
            new ExportLifeStyleBuddyQuery(new DateOnly(2026, 6, 1), new DateOnly(2026, 6, 30)), CancellationToken.None);

        result.Value.Select(e => e.Timestamp).Should().Equal("2026-06-01T12:00:00.000Z", "2026-06-10T12:00:00.000Z");
    }

    [Fact]
    public async Task Export_AnEntryWhoseRecipeIsGoneStillGetsANonBlankTitle()
    {
        _log.Entries.Add(Entry(recipe: new Recipe("Gone", _household)));
        _log.UnknownRecipes = true;

        var result = await ExportHandler().Handle(new ExportLifeStyleBuddyQuery(null, null), CancellationToken.None);

        result.Value.Single().Title.Should().Be("Cooked a meal");
    }

    [Fact]
    public async Task Export_Empty_IsAnEmptyArray()
    {
        var result = await ExportHandler().Handle(new ExportLifeStyleBuddyQuery(null, null), CancellationToken.None);

        result.IsError.Should().BeFalse();
        result.Value.Should().BeEmpty();
    }

    [Fact]
    public void ExportValidator_RejectsAnEndBeforeTheStart()
    {
        var validator = new ExportLifeStyleBuddyValidator();

        validator.Validate(new ExportLifeStyleBuddyQuery(new DateOnly(2026, 6, 2), new DateOnly(2026, 6, 1))).IsValid.Should().BeFalse();
        validator.Validate(new ExportLifeStyleBuddyQuery(null, new DateOnly(2026, 6, 1))).IsValid.Should().BeTrue();
    }

    private SyncCookingLogHandler SyncHandler() => new(_log, _user, new FixedTime(Now));

    private ExportLifeStyleBuddyHandler ExportHandler() => new(_log, _user);

    private sealed class FakeLog : ICookingLogRepository, ICookingLogSyncReader
    {
        public List<CookingLogEntry> Entries { get; } = [];
        public bool UnknownRecipes { get; set; }

        public void Add(CookingLogEntry entry) => Entries.Add(entry);
        public void Remove(CookingLogEntry entry) => Entries.Remove(entry);
        public Task<CookingLogEntry?> GetByIdAsync(CookingLogEntryId id, CancellationToken cancellationToken = default)
            => Task.FromResult(Entries.FirstOrDefault(e => e.Id == id));
        public Task<IReadOnlyList<CookingLogEntry>> GetByRecipeAndUserAsync(RecipeId recipeId, UserId userId, int limit, CancellationToken cancellationToken = default)
            => Task.FromResult<IReadOnlyList<CookingLogEntry>>(Entries.Where(e => e.RecipeId == recipeId && e.UserId == userId).Take(limit).ToList());
        public Task<IReadOnlyList<CookingLogEntry>> GetAllByUserAsync(UserId userId, CancellationToken cancellationToken = default)
            => Task.FromResult<IReadOnlyList<CookingLogEntry>>(Entries.Where(e => e.UserId == userId).ToList());
        public Task SaveChangesAsync(CancellationToken cancellationToken = default) => Task.CompletedTask;

        public Task<IReadOnlyList<CookingLogEntryId>> GetIdsAsync(UserId userId, CancellationToken cancellationToken = default)
            => Task.FromResult<IReadOnlyList<CookingLogEntryId>>(Entries.Where(e => e.UserId == userId).Select(e => e.Id).ToList());

        public Task<IReadOnlyList<CookingLogRow>> GetRowsAsync(
            UserId userId, DateTimeOffset? createdAfter, IReadOnlyCollection<CookingLogEntryId>? ids, CancellationToken cancellationToken = default)
        {
            var mine = Entries.Where(e => e.UserId == userId);
            if (createdAfter is not null || ids is { Count: > 0 })
            {
                mine = mine.Where(e => (createdAfter is not null && e.CreatedAt > createdAfter) || (ids is not null && ids.Contains(e.Id)));
            }
            return Task.FromResult<IReadOnlyList<CookingLogRow>>(
                mine.Select(e => new CookingLogRow(e, UnknownRecipes ? "" : "Soup")).ToList());
        }
    }

    private sealed class NoPersons : IPersonRepository
    {
        public Task<Person?> GetByIdAsync(PersonId id, CancellationToken cancellationToken = default) => Task.FromResult<Person?>(null);
        public Task<IReadOnlyList<Person>> GetAllAsync(CancellationToken cancellationToken = default) => Task.FromResult<IReadOnlyList<Person>>([]);
        public Task<IReadOnlyList<Person>> GetByIdsAsync(IEnumerable<PersonId> ids, CancellationToken cancellationToken = default) => Task.FromResult<IReadOnlyList<Person>>([]);
        public Task<IReadOnlyList<Person>> GetByHouseholdIdsAsync(IReadOnlyList<HouseholdId> householdIds, CancellationToken cancellationToken = default) => Task.FromResult<IReadOnlyList<Person>>([]);
        public Task AddAsync(Person person, CancellationToken cancellationToken = default) => Task.CompletedTask;
        public void Remove(Person person) { }
        public void RemoveRange(IEnumerable<Person> persons) { }
        public Task SaveChangesAsync(CancellationToken cancellationToken = default) => Task.CompletedTask;
    }

    private sealed class FakeCurrentUser(UserId userId, IReadOnlyList<HouseholdId> households) : ICurrentUser
    {
        public UserId UserId { get; } = userId;
        public Task<IReadOnlyList<HouseholdId>> GetHouseholdIdsAsync(CancellationToken ct) => Task.FromResult(households);
        public void InvalidateHouseholdCache() { }
    }

    private sealed class FixedTime(DateTimeOffset now) : TimeProvider
    {
        public override DateTimeOffset GetUtcNow() => now;
    }
}

using System.Net;
using System.Net.Http.Json;
using FluentAssertions;
using Recipes.Api.Tests.Infrastructure;
using Recipes.Application.Expenses.SyncExpenses;

namespace Recipes.Api.Tests.Expenses;

[Trait("Category", "Docker")]
public sealed class ExpensesSyncEndpointTests(IntegrationTestWebApplicationFactory factory)
    : IClassFixture<IntegrationTestWebApplicationFactory>
{
    private readonly HttpClient _client = factory.CreateAuthenticatedClient();
    private readonly Guid _householdId = factory.TestHousehold.Id.Value;

    [Fact]
    public async Task OfflineExpense_UsesClientId_ReplayIsHarmless_SyncTracksCreateAndDelete()
    {
        var id = Guid.NewGuid();
        var body = new
        {
            Amount = 12.5m, Currency = "EUR", ExpenseDate = DateOnly.FromDateTime(DateTime.UtcNow).ToString("yyyy-MM-dd"),
            Category = 1, Description = "Offline groceries", SourceType = 1, SourceReferenceId = (Guid?)null,
            HouseholdId = _householdId, Id = id,
        };

        (await _client.PostAsJsonAsync("/api/expenses", body)).StatusCode.Should().Be(HttpStatusCode.Created);
        (await _client.PostAsJsonAsync("/api/expenses", body)).StatusCode.Should().Be(HttpStatusCode.Created, "a replay is a no-op");

        var full = await SyncAsync("");
        full.Items.Where(i => i.Id == id).Should().ContainSingle().Which.Amount.Should().Be(12.5m);
        full.LiveIds.Should().Contain(id);

        var quiet = await SyncAsync($"?changedSince={Uri.EscapeDataString(full.ServerTime.ToString("O"))}");
        quiet.Items.Should().NotContain(i => i.Id == id);

        (await _client.DeleteAsync($"/api/expenses/{id}")).StatusCode.Should().Be(HttpStatusCode.NoContent);
        (await SyncAsync("")).LiveIds.Should().NotContain(id);
    }

    [Fact]
    public async Task Sync_FutureChangedSince_Returns400()
    {
        var future = Uri.EscapeDataString(DateTimeOffset.UtcNow.AddHours(1).ToString("O"));

        (await _client.GetAsync($"/api/expenses/sync?changedSince={future}")).StatusCode.Should().Be(HttpStatusCode.BadRequest);
    }

    private async Task<ExpenseSyncDto> SyncAsync(string query)
    {
        var response = await _client.GetAsync($"/api/expenses/sync{query}");
        response.StatusCode.Should().Be(HttpStatusCode.OK);
        return (await response.Content.ReadFromJsonAsync<ExpenseSyncDto>())!;
    }
}

using System.Net;
using System.Net.Http.Json;
using FluentAssertions;
using Recipes.Api.Tests.Infrastructure;
using Recipes.Application.MealPlans.SyncMealPlans;

namespace Recipes.Api.Tests.MealPlans;

[Trait("Category", "Docker")]
public sealed class MealPlansSyncEndpointTests(IntegrationTestWebApplicationFactory factory)
    : IClassFixture<IntegrationTestWebApplicationFactory>
{
    private readonly HttpClient _client = factory.CreateAuthenticatedClient();
    private readonly Guid _householdId = factory.TestHousehold.Id.Value;

    [Fact]
    public async Task Sync_FullThenIncremental_TracksCreateAndDelete()
    {
        var create = await _client.PostAsJsonAsync("/api/meal-plans", new { Name = "Sync week", HouseholdId = _householdId });
        create.IsSuccessStatusCode.Should().BeTrue();
        var planId = (await create.Content.ReadFromJsonAsync<System.Text.Json.JsonElement>()).GetProperty("id").GetGuid();

        var full = await SyncAsync("");
        full.Items.Should().Contain(p => p.Id == planId && p.Name == "Sync week");
        full.LiveIds.Should().Contain(planId);

        var quiet = await SyncAsync($"?changedSince={Uri.EscapeDataString(full.ServerTime.ToString("O"))}");
        quiet.Items.Should().NotContain(p => p.Id == planId);

        (await _client.DeleteAsync($"/api/meal-plans/{planId}")).IsSuccessStatusCode.Should().BeTrue();
        (await SyncAsync("")).LiveIds.Should().NotContain(planId);
    }

    [Fact]
    public async Task Sync_FutureChangedSince_Returns400()
    {
        var future = Uri.EscapeDataString(DateTimeOffset.UtcNow.AddHours(1).ToString("O"));

        (await _client.GetAsync($"/api/meal-plans/sync?changedSince={future}")).StatusCode.Should().Be(HttpStatusCode.BadRequest);
    }

    private async Task<MealPlanSyncDto> SyncAsync(string query)
    {
        var response = await _client.GetAsync($"/api/meal-plans/sync{query}");
        response.StatusCode.Should().Be(HttpStatusCode.OK);
        return (await response.Content.ReadFromJsonAsync<MealPlanSyncDto>())!;
    }
}

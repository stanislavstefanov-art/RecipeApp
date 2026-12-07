using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using FluentAssertions;
using Recipes.Api.Tests.Infrastructure;
using Recipes.Application.CookingLog.SyncCookingLog;
using Recipes.Application.Recipes.CreateRecipe;

namespace Recipes.Api.Tests.CookingLog;

[Trait("Category", "Docker")]
public sealed class CookingLogSyncEndpointTests(IntegrationTestWebApplicationFactory factory)
    : IClassFixture<IntegrationTestWebApplicationFactory>
{
    private readonly HttpClient _client = factory.CreateAuthenticatedClient();
    private readonly Guid _householdId = factory.TestHousehold.Id.Value;

    [Fact]
    public async Task OfflineLog_UsesClientId_ReplayIsHarmless_SyncTracksCreateAndDelete_AndExportMatchesTheFormat()
    {
        var recipe = await CreateRecipeAsync("Exported soup");
        var entryId = Guid.NewGuid();
        var body = new { RecipeId = recipe, CookedOn = DateOnly.FromDateTime(DateTime.UtcNow).ToString("yyyy-MM-dd"), Servings = 3, Notes = "tasty", Id = entryId };

        (await _client.PostAsJsonAsync("/api/cooking-log", body)).StatusCode.Should().Be(HttpStatusCode.Created);
        (await _client.PostAsJsonAsync("/api/cooking-log", body)).StatusCode.Should().Be(HttpStatusCode.Created, "a replay is a no-op");

        var full = await SyncAsync("");
        full.Items.Where(i => i.Id == entryId).Should().ContainSingle().Which.RecipeName.Should().Be("Exported soup");
        full.LiveIds.Should().Contain(entryId);

        var quiet = await SyncAsync($"?changedSince={Uri.EscapeDataString(full.ServerTime.ToString("O"))}");
        quiet.Items.Should().NotContain(i => i.Id == entryId);

        var export = JsonDocument.Parse(await _client.GetStringAsync("/api/cooking-log/export/lifestylebuddy")).RootElement;
        var mine = export.EnumerateArray().Single(e => e.GetProperty("title").GetString() == "Exported soup");
        mine.GetProperty("category").GetString().Should().Be("cooking");
        mine.GetProperty("attribute").GetString().Should().Be("INT");
        mine.GetProperty("timestamp").GetString().Should().EndWith("T12:00:00.000Z");
        mine.GetProperty("attributes").GetProperty("servings").GetInt32().Should().Be(3);

        (await _client.DeleteAsync($"/api/cooking-log/{entryId}")).StatusCode.Should().Be(HttpStatusCode.NoContent);
        (await SyncAsync("")).LiveIds.Should().NotContain(entryId);
    }

    [Fact]
    public async Task Sync_FutureChangedSince_Returns400()
    {
        var future = Uri.EscapeDataString(DateTimeOffset.UtcNow.AddHours(1).ToString("O"));

        (await _client.GetAsync($"/api/cooking-log/sync?changedSince={future}")).StatusCode.Should().Be(HttpStatusCode.BadRequest);
    }

    private async Task<Guid> CreateRecipeAsync(string name)
    {
        var response = await _client.PostAsJsonAsync("/api/recipes", new { Name = name, HouseholdId = _householdId });
        response.StatusCode.Should().Be(HttpStatusCode.Created);
        return (await response.Content.ReadFromJsonAsync<CreateRecipeResponse>())!.Id;
    }

    private async Task<CookingLogSyncDto> SyncAsync(string query)
    {
        var response = await _client.GetAsync($"/api/cooking-log/sync{query}");
        response.StatusCode.Should().Be(HttpStatusCode.OK);
        return (await response.Content.ReadFromJsonAsync<CookingLogSyncDto>())!;
    }
}

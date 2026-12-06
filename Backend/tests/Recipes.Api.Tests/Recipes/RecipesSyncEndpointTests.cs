using System.Net;
using System.Net.Http.Json;
using FluentAssertions;
using Recipes.Api.Tests.Infrastructure;
using Recipes.Application.Recipes.CreateRecipe;
using Recipes.Application.Recipes.SyncRecipes;

namespace Recipes.Api.Tests.Recipes;

[Trait("Category", "Docker")]
public sealed class RecipesSyncEndpointTests(IntegrationTestWebApplicationFactory factory)
    : IClassFixture<IntegrationTestWebApplicationFactory>
{
    private readonly HttpClient _client = factory.CreateAuthenticatedClient();
    private readonly Guid _householdId = factory.TestHousehold.Id.Value;

    [Fact]
    public async Task Sync_FullThenIncremental_ReturnsOnlyChangesAndTracksDeletes()
    {
        var created = await CreateRecipeAsync("Sync soup");

        var full = await SyncAsync("");
        full.Items.Should().Contain(i => i.Id == created);
        full.Items.Single(i => i.Id == created).Version.Should().Be(1);
        full.LiveIds.Should().Contain(created);

        var quiet = await SyncAsync($"?changedSince={Uri.EscapeDataString(full.ServerTime.ToString("O"))}");
        quiet.Items.Should().NotContain(i => i.Id == created);
        quiet.LiveIds.Should().Contain(created);

        var add = await _client.PostAsJsonAsync($"/api/recipes/{created}/ingredients", new { Name = "Salt", Quantity = 1, Unit = "tsp" });
        add.IsSuccessStatusCode.Should().BeTrue();
        var changed = await SyncAsync($"?changedSince={Uri.EscapeDataString(quiet.ServerTime.ToString("O"))}");
        var item = changed.Items.Single(i => i.Id == created);
        item.Version.Should().Be(2);
        item.Ingredients.Should().ContainSingle(i => i.Name == "Salt");

        var byId = await SyncAsync($"?ids={created}");
        byId.Items.Select(i => i.Id).Should().Equal(created);

        (await _client.DeleteAsync($"/api/recipes/{created}")).IsSuccessStatusCode.Should().BeTrue();
        var afterDelete = await SyncAsync($"?changedSince={Uri.EscapeDataString(changed.ServerTime.ToString("O"))}");
        afterDelete.LiveIds.Should().NotContain(created);
    }

    [Fact]
    public async Task Sync_FutureChangedSince_Returns400()
    {
        var future = Uri.EscapeDataString(DateTimeOffset.UtcNow.AddHours(1).ToString("O"));

        var response = await _client.GetAsync($"/api/recipes/sync?changedSince={future}");

        response.StatusCode.Should().Be(HttpStatusCode.BadRequest);
    }

    private async Task<Guid> CreateRecipeAsync(string name)
    {
        var response = await _client.PostAsJsonAsync("/api/recipes", new { Name = name, HouseholdId = _householdId });
        response.StatusCode.Should().Be(HttpStatusCode.Created);
        return (await response.Content.ReadFromJsonAsync<CreateRecipeResponse>())!.Id;
    }

    private async Task<RecipeSyncDto> SyncAsync(string query)
    {
        var response = await _client.GetAsync($"/api/recipes/sync{query}");
        response.StatusCode.Should().Be(HttpStatusCode.OK);
        return (await response.Content.ReadFromJsonAsync<RecipeSyncDto>())!;
    }
}

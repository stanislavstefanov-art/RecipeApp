using System.Net;
using System.Net.Http.Json;
using FluentAssertions;
using Recipes.Api.Tests.Infrastructure;
using Recipes.Application.ShoppingLists.SyncShoppingLists;

namespace Recipes.Api.Tests.ShoppingLists;

[Trait("Category", "Docker")]
public sealed class ShoppingListsSyncEndpointTests(IntegrationTestWebApplicationFactory factory)
    : IClassFixture<IntegrationTestWebApplicationFactory>
{
    private readonly HttpClient _client = factory.CreateAuthenticatedClient();
    private readonly Guid _householdId = factory.TestHousehold.Id.Value;

    [Fact]
    public async Task OfflineCreateAndItems_UseClientIds_ReplayIsHarmless_AndSyncTracksChanges()
    {
        var listId = Guid.NewGuid();
        var itemId = Guid.NewGuid();

        var create = await _client.PostAsJsonAsync("/api/shopping-lists", new { Name = "Offline list", HouseholdId = _householdId, Id = listId });
        create.StatusCode.Should().Be(HttpStatusCode.Created);
        (await _client.PostAsJsonAsync("/api/shopping-lists", new { Name = "Offline list", HouseholdId = _householdId, Id = listId }))
            .StatusCode.Should().Be(HttpStatusCode.Created, "replaying the same create is a no-op");

        var add = await _client.PostAsJsonAsync($"/api/shopping-lists/{listId}/items/manual", new { ProductName = "Milk", Quantity = 2, Unit = "l", Id = itemId });
        add.StatusCode.Should().Be(HttpStatusCode.NoContent);
        (await _client.PostAsJsonAsync($"/api/shopping-lists/{listId}/items/manual", new { ProductName = "Milk", Quantity = 2, Unit = "l", Id = itemId }))
            .StatusCode.Should().Be(HttpStatusCode.NoContent);

        var full = await SyncAsync("");
        var list = full.Items.Single(l => l.Id == listId);
        list.Items.Should().ContainSingle(i => i.Id == itemId && i.Quantity == 2, "no duplicate line from the replay");
        full.LiveIds.Should().Contain(listId);

        var quiet = await SyncAsync($"?changedSince={Uri.EscapeDataString(full.ServerTime.ToString("O"))}");
        quiet.Items.Should().NotContain(l => l.Id == listId);

        (await _client.PostAsync($"/api/shopping-lists/{listId}/items/{itemId}/purchase", null)).StatusCode.Should().Be(HttpStatusCode.NoContent);
        var changed = await SyncAsync($"?changedSince={Uri.EscapeDataString(quiet.ServerTime.ToString("O"))}");
        changed.Items.Single(l => l.Id == listId).Items.Single().IsPurchased.Should().BeTrue("a child-only change bumps the list");

        (await _client.DeleteAsync($"/api/shopping-lists/{listId}")).StatusCode.Should().Be(HttpStatusCode.NoContent);
        var afterDelete = await SyncAsync($"?changedSince={Uri.EscapeDataString(changed.ServerTime.ToString("O"))}");
        afterDelete.LiveIds.Should().NotContain(listId);
    }

    [Fact]
    public async Task Sync_FutureChangedSince_Returns400()
    {
        var future = Uri.EscapeDataString(DateTimeOffset.UtcNow.AddHours(1).ToString("O"));

        (await _client.GetAsync($"/api/shopping-lists/sync?changedSince={future}")).StatusCode.Should().Be(HttpStatusCode.BadRequest);
    }

    private async Task<ShoppingListSyncDto> SyncAsync(string query)
    {
        var response = await _client.GetAsync($"/api/shopping-lists/sync{query}");
        response.StatusCode.Should().Be(HttpStatusCode.OK);
        return (await response.Content.ReadFromJsonAsync<ShoppingListSyncDto>())!;
    }
}

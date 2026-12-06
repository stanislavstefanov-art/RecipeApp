using System.Net;
using System.Net.Http.Json;
using FluentAssertions;
using Recipes.Api.Tests.Infrastructure;
using Recipes.Application.Recipes.CreateRecipe;
using Recipes.Application.Recipes.GetRecipe;
using Recipes.Application.Recipes.SyncRecipes;

namespace Recipes.Api.Tests.Recipes;

[Trait("Category", "Docker")]
public sealed class RecipesOfflineEditingEndpointTests(IntegrationTestWebApplicationFactory factory)
    : IClassFixture<IntegrationTestWebApplicationFactory>
{
    private readonly HttpClient _client = factory.CreateAuthenticatedClient();
    private readonly Guid _householdId = factory.TestHousehold.Id.Value;

    [Fact]
    public async Task CreateRecipe_WithClientIdSentTwice_ReturnsSameIdAndKeepsOneRecipe()
    {
        var id = Guid.NewGuid();
        var body = new { Name = "Offline soup", HouseholdId = _householdId, Id = id };

        var first = await _client.PostAsJsonAsync("/api/recipes", body);
        var second = await _client.PostAsJsonAsync("/api/recipes", body);

        first.StatusCode.Should().Be(HttpStatusCode.Created);
        second.StatusCode.Should().Be(HttpStatusCode.Created);
        (await GetAsync(id)).Id.Should().Be(id);
        var sync = await _client.GetFromJsonAsync<RecipeSyncDto>("/api/recipes/sync");
        sync!.LiveIds.Count(x => x == id).Should().Be(1);
    }

    [Fact]
    public async Task AddIngredient_WithClientIdSentTwice_AddsOnce()
    {
        var recipeId = await CreateAsync("Salty");
        var ingredientId = Guid.NewGuid();
        var body = new { Name = "Salt", Quantity = 1, Unit = "tsp", Id = ingredientId };

        (await _client.PostAsJsonAsync($"/api/recipes/{recipeId}/ingredients", body)).IsSuccessStatusCode.Should().BeTrue();
        (await _client.PostAsJsonAsync($"/api/recipes/{recipeId}/ingredients", body)).IsSuccessStatusCode.Should().BeTrue();

        var recipe = await GetAsync(recipeId);
        recipe.Ingredients.Should().ContainSingle(i => i.Id == ingredientId);
    }

    [Fact]
    public async Task Rename_WithStaleExpectedName_Returns409AndKeepsTheName()
    {
        var recipeId = await CreateAsync("Theirs");

        var response = await _client.PutAsJsonAsync($"/api/recipes/{recipeId}", new { Name = "Mine", ExpectedName = "Original" });

        response.StatusCode.Should().Be(HttpStatusCode.Conflict);
        (await GetAsync(recipeId)).Name.Should().Be("Theirs");
    }

    [Fact]
    public async Task Rename_WithMatchingExpectedName_Applies()
    {
        var recipeId = await CreateAsync("Original");

        var response = await _client.PutAsJsonAsync($"/api/recipes/{recipeId}", new { Name = "Mine", ExpectedName = "Original" });

        response.StatusCode.Should().Be(HttpStatusCode.NoContent);
        (await GetAsync(recipeId)).Name.Should().Be("Mine");
    }

    [Fact]
    public async Task MoveStep_RetriedWithTheSameIdempotencyKey_MovesOnce()
    {
        var recipeId = await CreateAsync("Steps");
        var first = Guid.NewGuid();
        var second = Guid.NewGuid();
        var third = Guid.NewGuid();
        foreach (var (id, text) in new[] { (first, "One"), (second, "Two"), (third, "Three") })
        {
            (await _client.PostAsJsonAsync($"/api/recipes/{recipeId}/steps", new { Instruction = text, Id = id }))
                .IsSuccessStatusCode.Should().BeTrue();
        }

        for (var attempt = 0; attempt < 2; attempt++)
        {
            using var request = new HttpRequestMessage(HttpMethod.Post, $"/api/recipes/{recipeId}/steps/{third}/move")
            {
                Content = JsonContent.Create(new { Direction = "up" }),
            };
            request.Headers.Add("Idempotency-Key", "move-1");
            var response = await _client.SendAsync(request);
            response.IsSuccessStatusCode.Should().BeTrue();
            if (attempt == 1)
            {
                response.Headers.GetValues("Idempotency-Replayed").Should().Contain("true");
            }
        }

        var recipe = await GetAsync(recipeId);
        recipe.Steps.OrderBy(s => s.Order).Select(s => s.Instruction).Should().Equal("One", "Three", "Two");
    }

    [Fact]
    public async Task Recipe_ExposesItsHouseholdId()
    {
        var recipeId = await CreateAsync("With household");

        (await GetAsync(recipeId)).HouseholdId.Should().Be(_householdId);
    }

    private async Task<Guid> CreateAsync(string name)
    {
        var response = await _client.PostAsJsonAsync("/api/recipes", new { Name = name, HouseholdId = _householdId });
        response.StatusCode.Should().Be(HttpStatusCode.Created);
        return (await response.Content.ReadFromJsonAsync<CreateRecipeResponse>())!.Id;
    }

    private async Task<RecipeDto> GetAsync(Guid id)
        => (await _client.GetFromJsonAsync<RecipeDto>($"/api/recipes/{id}"))!;
}

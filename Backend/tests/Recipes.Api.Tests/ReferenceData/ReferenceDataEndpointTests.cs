using System.Net;
using System.Net.Http.Json;
using FluentAssertions;
using Recipes.Api.Tests.Infrastructure;
using Recipes.Application.ReferenceData.GetReferenceData;

namespace Recipes.Api.Tests.ReferenceData;

[Trait("Category", "Docker")]
public sealed class ReferenceDataEndpointTests(IntegrationTestWebApplicationFactory factory)
    : IClassFixture<IntegrationTestWebApplicationFactory>
{
    private readonly HttpClient _client = factory.CreateAuthenticatedClient();

    [Fact]
    public async Task ReferenceData_ReturnsTheUsersHouseholdsAndProducts()
    {
        var product = await _client.PostAsJsonAsync("/api/products", new { Name = "Reference tomato" });
        product.IsSuccessStatusCode.Should().BeTrue();

        var response = await _client.GetAsync("/api/reference-data");

        response.StatusCode.Should().Be(HttpStatusCode.OK);
        var data = (await response.Content.ReadFromJsonAsync<ReferenceDataDto>())!;
        data.Households.Should().Contain(h => h.Id == factory.TestHousehold.Id.Value);
        data.Products.Should().Contain(p => p.Name == "Reference tomato");
    }

    [Fact]
    public async Task ReferenceData_WithoutAToken_Is401()
    {
        var anonymous = factory.CreateClient();

        (await anonymous.GetAsync("/api/reference-data")).StatusCode.Should().Be(HttpStatusCode.Unauthorized);
    }
}

using FluentAssertions;
using Recipes.Application.Recipes;
using Recipes.Domain.Entities;
using Recipes.Domain.Primitives;

namespace Recipes.Application.Tests.Recipes;

public sealed class RecipeDtoMapperTests
{
    [Fact]
    public void ToDto_ExposesTheHouseholdId()
    {
        var household = HouseholdId.New();
        var recipe = new Recipe("Soup", household);

        var dto = RecipeDtoMapper.ToDto(recipe, UserId.New());

        dto.HouseholdId.Should().Be(household.Value);
    }

    [Fact]
    public void ToDto_RecipeWithoutHousehold_HasNullHouseholdId()
    {
        var dto = RecipeDtoMapper.ToDto(new Recipe("Soup"), UserId.New());

        dto.HouseholdId.Should().BeNull();
    }
}

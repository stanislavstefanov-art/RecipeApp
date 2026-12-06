using FluentAssertions;
using Recipes.Domain.Entities;
using Recipes.Domain.Events;
using Recipes.Domain.Primitives;

namespace Recipes.Domain.Tests.Entities;

public class RecipeClientIdTests
{
    [Fact]
    public void Constructor_WithClientId_UsesIt()
    {
        var id = RecipeId.New();

        var recipe = new Recipe("Pasta", householdId: null, id: id);

        recipe.Id.Should().Be(id);
    }

    [Fact]
    public void Constructor_WithClientId_RaisesRecipeCreatedWithThatId()
    {
        var id = RecipeId.New();

        var recipe = new Recipe("Pasta", householdId: null, id: id);

        recipe.DomainEvents.OfType<RecipeCreated>().Single().RecipeId.Should().Be(id);
    }

    [Fact]
    public void Constructor_WithoutClientId_GeneratesOne()
    {
        var recipe = new Recipe("Pasta");

        recipe.Id.Value.Should().NotBe(Guid.Empty);
    }

    [Fact]
    public void AddIngredient_WithClientId_UsesIt()
    {
        var recipe = new Recipe("Pasta");
        var id = RecipeIngredientId.New();

        recipe.AddIngredient("Salt", 1, "tsp", id);

        recipe.Ingredients.Single().Id.Should().Be(id);
    }

    [Fact]
    public void AddIngredient_SameClientIdTwice_AddsOnlyOnce()
    {
        var recipe = new Recipe("Pasta");
        var id = RecipeIngredientId.New();

        recipe.AddIngredient("Salt", 1, "tsp", id);
        recipe.ClearDomainEvents();
        recipe.AddIngredient("Salt", 1, "tsp", id);

        recipe.Ingredients.Should().HaveCount(1);
        recipe.DomainEvents.Should().BeEmpty();
    }

    [Fact]
    public void AddStep_WithClientId_UsesItAndAppendsInOrder()
    {
        var recipe = new Recipe("Pasta");
        recipe.AddStep("Boil");
        var id = RecipeStepId.New();

        recipe.AddStep("Serve", id);

        var step = recipe.Steps.Single(s => s.Id == id);
        step.Order.Should().Be(2);
    }

    [Fact]
    public void AddStep_SameClientIdTwice_AddsOnlyOnce()
    {
        var recipe = new Recipe("Pasta");
        var id = RecipeStepId.New();

        recipe.AddStep("Boil", id);
        recipe.AddStep("Boil", id);

        recipe.Steps.Should().HaveCount(1);
    }
}

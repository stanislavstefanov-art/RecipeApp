using FluentAssertions;
using Recipes.Application.Recipes.AddIngredientToRecipe;
using Recipes.Application.Recipes.AddStepToRecipe;
using Recipes.Application.Tests.Support;
using Recipes.Domain.Entities;

namespace Recipes.Application.Tests.Recipes.AddChildren;

public sealed class AddIngredientAndStepHandlerTests
{
    [Fact]
    public async Task AddIngredient_WithClientId_UsesIt()
    {
        var recipe = new Recipe("Soup");
        var repo = new InMemoryRecipeRepository(recipe);
        var handler = new AddIngredientToRecipeHandler(repo, repo);
        var id = Guid.NewGuid();

        var result = await handler.Handle(
            new AddIngredientToRecipeCommand(recipe.Id.Value, "Salt", 1, "tsp", id), CancellationToken.None);

        result.IsError.Should().BeFalse();
        recipe.Ingredients.Single().Id.Value.Should().Be(id);
    }

    [Fact]
    public async Task AddIngredient_SameClientIdRetried_AddsOnce()
    {
        var recipe = new Recipe("Soup");
        var repo = new InMemoryRecipeRepository(recipe);
        var handler = new AddIngredientToRecipeHandler(repo, repo);
        var command = new AddIngredientToRecipeCommand(recipe.Id.Value, "Salt", 1, "tsp", Guid.NewGuid());

        await handler.Handle(command, CancellationToken.None);
        var second = await handler.Handle(command, CancellationToken.None);

        second.IsError.Should().BeFalse();
        recipe.Ingredients.Should().HaveCount(1);
    }

    [Fact]
    public async Task AddIngredient_IdUsedByAnotherRecipe_ReturnsConflict()
    {
        var other = new Recipe("Other");
        var taken = other.AddIngredient("Pepper", 1, "tsp");
        var recipe = new Recipe("Soup");
        var repo = new InMemoryRecipeRepository(recipe, other);
        var handler = new AddIngredientToRecipeHandler(repo, repo);

        var result = await handler.Handle(
            new AddIngredientToRecipeCommand(recipe.Id.Value, "Salt", 1, "tsp", taken.Id.Value),
            CancellationToken.None);

        result.FirstError.Code.Should().Be("Ingredient.IdInUse");
        result.FirstError.Type.Should().Be(ErrorOr.ErrorType.Conflict);
        recipe.Ingredients.Should().BeEmpty();
    }

    [Fact]
    public async Task AddIngredient_UnknownRecipe_ReturnsNotFound()
    {
        var repo = new InMemoryRecipeRepository();
        var handler = new AddIngredientToRecipeHandler(repo, repo);

        var result = await handler.Handle(
            new AddIngredientToRecipeCommand(Guid.NewGuid(), "Salt", 1, "tsp"), CancellationToken.None);

        result.FirstError.Type.Should().Be(ErrorOr.ErrorType.NotFound);
    }

    [Fact]
    public async Task AddStep_WithClientId_UsesIt()
    {
        var recipe = new Recipe("Soup");
        var repo = new InMemoryRecipeRepository(recipe);
        var handler = new AddStepToRecipeHandler(repo, repo);
        var id = Guid.NewGuid();

        var result = await handler.Handle(
            new AddStepToRecipeCommand(recipe.Id.Value, "Boil", id), CancellationToken.None);

        result.IsError.Should().BeFalse();
        recipe.Steps.Single().Id.Value.Should().Be(id);
    }

    [Fact]
    public async Task AddStep_SameClientIdRetried_AddsOnce()
    {
        var recipe = new Recipe("Soup");
        var repo = new InMemoryRecipeRepository(recipe);
        var handler = new AddStepToRecipeHandler(repo, repo);
        var command = new AddStepToRecipeCommand(recipe.Id.Value, "Boil", Guid.NewGuid());

        await handler.Handle(command, CancellationToken.None);
        await handler.Handle(command, CancellationToken.None);

        recipe.Steps.Should().HaveCount(1);
    }

    [Fact]
    public async Task AddStep_IdUsedByAnotherRecipe_ReturnsConflict()
    {
        var other = new Recipe("Other");
        var taken = other.AddStep("Chop");
        var recipe = new Recipe("Soup");
        var repo = new InMemoryRecipeRepository(recipe, other);
        var handler = new AddStepToRecipeHandler(repo, repo);

        var result = await handler.Handle(
            new AddStepToRecipeCommand(recipe.Id.Value, "Boil", taken.Id.Value), CancellationToken.None);

        result.FirstError.Code.Should().Be("Step.IdInUse");
        recipe.Steps.Should().BeEmpty();
    }
}

using ErrorOr;
using FluentAssertions;
using Recipes.Application.Recipes.SetAppropriateForMealTypes;
using Recipes.Application.Recipes.SetMealsPerCook;
using Recipes.Application.Recipes.SetRecipeDifficulty;
using Recipes.Application.Recipes.SetRecipeOrigin;
using Recipes.Application.Recipes.SetRecipeType;
using Recipes.Application.Recipes.SetSeasonality;
using Recipes.Application.Recipes.UpdateIngredientInRecipe;
using Recipes.Application.Recipes.UpdateRecipe;
using Recipes.Application.Recipes.UpdateStep;
using Recipes.Application.Tests.Support;
using Recipes.Domain.Entities;
using Recipes.Domain.Enums;

namespace Recipes.Application.Tests.Recipes.Overwrite;

/// <summary>Field-level conflict behaviour of every overwriting command (see ConflictCheck).</summary>
public sealed class OverwriteConflictTests
{
    private static (Recipe recipe, InMemoryRecipeRepository repo) Setup(Action<Recipe>? configure = null)
    {
        var recipe = new Recipe("Soup");
        configure?.Invoke(recipe);
        return (recipe, new InMemoryRecipeRepository(recipe));
    }

    private static void AssertConflict<T>(ErrorOr<T> result)
    {
        result.IsError.Should().BeTrue();
        result.FirstError.Type.Should().Be(ErrorType.Conflict);
        result.FirstError.Code.Should().Be("Recipe.Conflict");
    }

    // --- Rename ---

    [Fact]
    public async Task Rename_ExpectedMismatch_ReturnsConflictAndKeepsName()
    {
        var (recipe, repo) = Setup();
        var result = await new UpdateRecipeHandler(repo).Handle(
            new UpdateRecipeCommand(recipe.Id.Value, "Mine", ExpectedName: "Old"), default);

        AssertConflict(result);
        recipe.Name.Value.Should().Be("Soup");
    }

    [Fact]
    public async Task Rename_ExpectedMatches_Applies()
    {
        var (recipe, repo) = Setup();
        var result = await new UpdateRecipeHandler(repo).Handle(
            new UpdateRecipeCommand(recipe.Id.Value, "Mine", ExpectedName: "Soup"), default);

        result.IsError.Should().BeFalse();
        recipe.Name.Value.Should().Be("Mine");
    }

    [Fact]
    public async Task Rename_AlreadyApplied_SucceedsEvenWithStaleExpected()
    {
        var (recipe, repo) = Setup(r => r.Rename("Mine"));
        var result = await new UpdateRecipeHandler(repo).Handle(
            new UpdateRecipeCommand(recipe.Id.Value, "Mine", ExpectedName: "Old"), default);

        result.IsError.Should().BeFalse();
    }

    [Fact]
    public async Task Rename_NoExpected_Applies()
    {
        var (recipe, repo) = Setup();
        var result = await new UpdateRecipeHandler(repo).Handle(new UpdateRecipeCommand(recipe.Id.Value, "Mine"), default);

        result.IsError.Should().BeFalse();
        recipe.Name.Value.Should().Be("Mine");
    }

    // --- Ingredient ---

    [Fact]
    public async Task UpdateIngredient_ExpectedMismatch_ReturnsConflict()
    {
        var (recipe, repo) = Setup(r => r.AddIngredient("Salt", 3, "tsp"));
        var id = recipe.Ingredients.Single().Id.Value;

        var result = await new UpdateIngredientInRecipeHandler(repo).Handle(
            new UpdateIngredientInRecipeCommand(recipe.Id.Value, id, "Salt", 2, "tsp",
                ExpectedName: "Salt", ExpectedQuantity: 1, ExpectedUnit: "tsp"), default);

        AssertConflict(result);
        recipe.Ingredients.Single().Quantity.Should().Be(3);
    }

    [Fact]
    public async Task UpdateIngredient_ExpectedMatches_Applies()
    {
        var (recipe, repo) = Setup(r => r.AddIngredient("Salt", 1, "tsp"));
        var id = recipe.Ingredients.Single().Id.Value;

        var result = await new UpdateIngredientInRecipeHandler(repo).Handle(
            new UpdateIngredientInRecipeCommand(recipe.Id.Value, id, "Salt", 2, "tsp",
                ExpectedName: "Salt", ExpectedQuantity: 1, ExpectedUnit: "tsp"), default);

        result.IsError.Should().BeFalse();
        recipe.Ingredients.Single().Quantity.Should().Be(2);
    }

    [Fact]
    public async Task UpdateIngredient_AlreadyApplied_Succeeds()
    {
        var (recipe, repo) = Setup(r => r.AddIngredient("Salt", 2, "tsp"));
        var id = recipe.Ingredients.Single().Id.Value;

        var result = await new UpdateIngredientInRecipeHandler(repo).Handle(
            new UpdateIngredientInRecipeCommand(recipe.Id.Value, id, "Salt", 2, "tsp",
                ExpectedName: "Salt", ExpectedQuantity: 1, ExpectedUnit: "tsp"), default);

        result.IsError.Should().BeFalse();
    }

    [Fact]
    public async Task UpdateIngredient_Missing_ReturnsNotFound()
    {
        var (recipe, repo) = Setup();

        var result = await new UpdateIngredientInRecipeHandler(repo).Handle(
            new UpdateIngredientInRecipeCommand(recipe.Id.Value, Guid.NewGuid(), "Salt", 2, "tsp"), default);

        result.FirstError.Type.Should().Be(ErrorType.NotFound);
    }

    // --- Step ---

    [Fact]
    public async Task UpdateStep_ExpectedMismatch_ReturnsConflict()
    {
        var (recipe, repo) = Setup(r => r.AddStep("Theirs"));
        var id = recipe.Steps.Single().Id.Value;

        var result = await new UpdateStepHandler(repo).Handle(
            new UpdateStepCommand(recipe.Id.Value, id, "Mine", ExpectedInstruction: "Old"), default);

        AssertConflict(result);
        recipe.Steps.Single().Instruction.Should().Be("Theirs");
    }

    [Fact]
    public async Task UpdateStep_ExpectedMatches_Applies()
    {
        var (recipe, repo) = Setup(r => r.AddStep("Old"));
        var id = recipe.Steps.Single().Id.Value;

        var result = await new UpdateStepHandler(repo).Handle(
            new UpdateStepCommand(recipe.Id.Value, id, "Mine", ExpectedInstruction: "Old"), default);

        result.IsError.Should().BeFalse();
        recipe.Steps.Single().Instruction.Should().Be("Mine");
    }

    // --- Scalar setters ---

    [Fact]
    public async Task SetType_ExpectedMismatch_ReturnsConflict()
    {
        var (recipe, repo) = Setup(r => r.SetRecipeType(RecipeType.Salad));

        var result = await new SetRecipeTypeHandler(repo).Handle(
            new SetRecipeTypeCommand(recipe.Id.Value, 3, ExpectedValue: 1), default);

        AssertConflict(result);
        recipe.RecipeType.Should().Be(RecipeType.Salad);
    }

    [Fact]
    public async Task SetType_ExpectedMatches_Applies()
    {
        var (recipe, repo) = Setup();

        var result = await new SetRecipeTypeHandler(repo).Handle(
            new SetRecipeTypeCommand(recipe.Id.Value, 3, ExpectedValue: 1), default);

        result.IsError.Should().BeFalse();
        recipe.RecipeType.Should().Be(RecipeType.Appetizer);
    }

    [Fact]
    public async Task SetOrigin_ExpectedMismatch_ReturnsConflict()
    {
        var (recipe, repo) = Setup(r => r.SetOrigin(RecipeOrigin.Bought));

        var result = await new SetRecipeOriginHandler(repo).Handle(
            new SetRecipeOriginCommand(recipe.Id.Value, 2, ExpectedValue: 1), default);

        AssertConflict(result);
    }

    [Fact]
    public async Task SetMealsPerCook_ExpectedMismatch_ReturnsConflict()
    {
        var (recipe, repo) = Setup(r => r.SetMealsPerCook(2));

        var result = await new SetMealsPerCookHandler(repo).Handle(
            new SetMealsPerCookCommand(recipe.Id.Value, 1, ExpectedValue: 1), default);

        AssertConflict(result);
        recipe.MealsPerCook.Should().Be(2);
    }

    [Fact]
    public async Task SetSeasonality_ExpectedMismatch_ReturnsConflict()
    {
        var (recipe, repo) = Setup(r => r.SetSeasonality(Season.Winter));

        var result = await new SetSeasonalityHandler(repo).Handle(
            new SetSeasonalityCommand(recipe.Id.Value, 2, ExpectedValue: 0), default);

        AssertConflict(result);
    }

    [Fact]
    public async Task SetSeasonality_NoExpected_Applies()
    {
        var (recipe, repo) = Setup(r => r.SetSeasonality(Season.Winter));

        var result = await new SetSeasonalityHandler(repo).Handle(
            new SetSeasonalityCommand(recipe.Id.Value, 2), default);

        result.IsError.Should().BeFalse();
        recipe.Seasonality.Should().Be(Season.Summer);
    }

    // --- Difficulty (nullable) ---

    [Fact]
    public async Task SetDifficulty_ExpectedNullButServerHasValue_ReturnsConflict()
    {
        var (recipe, repo) = Setup(r => r.SetDifficulty(DifficultyLevel.Hard));

        var result = await new SetRecipeDifficultyHandler(repo).Handle(
            new SetRecipeDifficultyCommand(recipe.Id.Value, 1, ExpectedDifficultyLevel: null, HasExpectedDifficulty: true),
            default);

        AssertConflict(result);
        recipe.Difficulty.Should().Be(DifficultyLevel.Hard);
    }

    [Fact]
    public async Task SetDifficulty_ExpectedNullAndServerNull_Applies()
    {
        var (recipe, repo) = Setup();

        var result = await new SetRecipeDifficultyHandler(repo).Handle(
            new SetRecipeDifficultyCommand(recipe.Id.Value, 2, ExpectedDifficultyLevel: null, HasExpectedDifficulty: true),
            default);

        result.IsError.Should().BeFalse();
        recipe.Difficulty.Should().Be(DifficultyLevel.Medium);
    }

    // --- Suitable meal types (set semantics, order ignored) ---

    [Fact]
    public async Task SetMealTypes_ExpectedMismatch_ReturnsConflict()
    {
        var (recipe, repo) = Setup(r => r.SetAppropriateForMealTypes([MealType.Lunch]));

        var result = await new SetAppropriateForMealTypesHandler(repo).Handle(
            new SetAppropriateForMealTypesCommand(recipe.Id.Value, [3], ExpectedMealTypes: [1]), default);

        AssertConflict(result);
    }

    [Fact]
    public async Task SetMealTypes_ExpectedMatchesIgnoringOrder_Applies()
    {
        var (recipe, repo) = Setup(r => r.SetAppropriateForMealTypes([MealType.Breakfast, MealType.Lunch]));

        var result = await new SetAppropriateForMealTypesHandler(repo).Handle(
            new SetAppropriateForMealTypesCommand(recipe.Id.Value, [3], ExpectedMealTypes: [2, 1]), default);

        result.IsError.Should().BeFalse();
        recipe.AppropriateForMealTypes.Should().Equal(MealType.Dinner);
    }
}

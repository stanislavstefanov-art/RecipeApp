namespace Recipes.Application.Recipes.AddStepToRecipe;

public sealed record AddStepToRecipeRequest(string Instruction, Guid? Id = null);

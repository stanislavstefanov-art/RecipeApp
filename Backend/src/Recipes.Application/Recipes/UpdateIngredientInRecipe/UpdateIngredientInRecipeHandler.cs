using ErrorOr;
using MediatR;
using Recipes.Application.Common;
using Recipes.Domain.Primitives;
using Recipes.Domain.Repositories;

namespace Recipes.Application.Recipes.UpdateIngredientInRecipe;

public sealed class UpdateIngredientInRecipeHandler : IRequestHandler<UpdateIngredientInRecipeCommand, ErrorOr<Success>>
{
    private readonly IRecipeRepository _repository;

    public UpdateIngredientInRecipeHandler(IRecipeRepository repository)
    {
        _repository = repository;
    }

    public async Task<ErrorOr<Success>> Handle(
        UpdateIngredientInRecipeCommand request,
        CancellationToken cancellationToken)
    {
        var recipeId = RecipeId.From(request.RecipeId);
        var recipe = await _repository.GetByIdAsync(recipeId, cancellationToken);

        if (recipe is null)
            return Error.NotFound("Recipe.NotFound", $"Recipe '{request.RecipeId}' was not found.");

        var ingredientId = RecipeIngredientId.From(request.IngredientId);
        var current = recipe.Ingredients.SingleOrDefault(i => i.Id == ingredientId);
        if (current is null)
            return Error.NotFound("Ingredient.NotFound", $"Ingredient '{request.IngredientId}' was not found.");

        var hasExpected = request.ExpectedName is not null && request.ExpectedQuantity.HasValue;
        if (ConflictCheck.IsConflict(
                (current.Name, current.Quantity, current.Unit),
                (request.Name.Trim(), request.Quantity, request.Unit?.Trim() ?? string.Empty),
                (request.ExpectedName ?? string.Empty, request.ExpectedQuantity ?? 0m, request.ExpectedUnit ?? string.Empty),
                hasExpected))
        {
            return ConflictCheck.ConflictError($"Ingredient '{current.Name}'");
        }

        recipe.UpdateIngredient(ingredientId, request.Name, request.Quantity, request.Unit);
        await _repository.SaveChangesAsync(cancellationToken);

        return Result.Success;
    }
}

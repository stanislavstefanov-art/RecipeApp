using ErrorOr;
using MediatR;
using Recipes.Domain.Primitives;
using Recipes.Domain.Repositories;

namespace Recipes.Application.Recipes.AddIngredientToRecipe;

public sealed class AddIngredientToRecipeHandler : IRequestHandler<AddIngredientToRecipeCommand, ErrorOr<Success>>
{
    private readonly IRecipeRepository _repository;
    private readonly IRecipeChildIdLookup _childIds;

    public AddIngredientToRecipeHandler(IRecipeRepository repository, IRecipeChildIdLookup childIds)
    {
        _repository = repository;
        _childIds = childIds;
    }

    public async Task<ErrorOr<Success>> Handle(
        AddIngredientToRecipeCommand request,
        CancellationToken cancellationToken)
    {
        var recipeId = RecipeId.From(request.RecipeId);
        var recipe = await _repository.GetByIdAsync(recipeId, cancellationToken);

        if (recipe is null)
        {
            return Error.NotFound("Recipe.NotFound", $"Recipe '{request.RecipeId}' was not found.");
        }

        RecipeIngredientId? clientId = null;
        if (request.Id.HasValue)
        {
            clientId = RecipeIngredientId.From(request.Id.Value);
            if (await _childIds.IngredientIdUsedByOtherRecipeAsync(clientId.Value, recipeId, cancellationToken))
            {
                return Error.Conflict("Ingredient.IdInUse", "This ingredient id is already in use.");
            }
        }

        var alreadyThere = clientId.HasValue && recipe.Ingredients.Any(i => i.Id == clientId.Value);
        recipe.AddIngredient(request.Name, request.Quantity, request.Unit, clientId);

        if (!alreadyThere)
        {
            await _repository.SaveChangesAsync(cancellationToken);
        }

        return Result.Success;
    }
}

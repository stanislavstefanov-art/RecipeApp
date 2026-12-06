using ErrorOr;
using MediatR;
using Recipes.Domain.Primitives;
using Recipes.Domain.Repositories;

namespace Recipes.Application.Recipes.AddStepToRecipe;

public sealed class AddStepToRecipeHandler : IRequestHandler<AddStepToRecipeCommand, ErrorOr<Success>>
{
    private readonly IRecipeRepository _repository;
    private readonly IRecipeChildIdLookup _childIds;

    public AddStepToRecipeHandler(IRecipeRepository repository, IRecipeChildIdLookup childIds)
    {
        _repository = repository;
        _childIds = childIds;
    }

    public async Task<ErrorOr<Success>> Handle(
        AddStepToRecipeCommand request,
        CancellationToken cancellationToken)
    {
        var recipeId = RecipeId.From(request.RecipeId);
        var recipe = await _repository.GetByIdAsync(recipeId, cancellationToken);

        if (recipe is null)
        {
            return Error.NotFound("Recipe.NotFound", $"Recipe '{request.RecipeId}' was not found.");
        }

        RecipeStepId? clientId = null;
        if (request.Id.HasValue)
        {
            clientId = RecipeStepId.From(request.Id.Value);
            if (await _childIds.StepIdUsedByOtherRecipeAsync(clientId.Value, recipeId, cancellationToken))
            {
                return Error.Conflict("Step.IdInUse", "This step id is already in use.");
            }
        }

        var alreadyThere = clientId.HasValue && recipe.Steps.Any(s => s.Id == clientId.Value);
        recipe.AddStep(request.Instruction, clientId);

        if (!alreadyThere)
        {
            await _repository.SaveChangesAsync(cancellationToken);
        }

        return Result.Success;
    }
}

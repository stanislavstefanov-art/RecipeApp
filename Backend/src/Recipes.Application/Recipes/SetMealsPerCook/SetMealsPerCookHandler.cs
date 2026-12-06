using ErrorOr;
using MediatR;
using Recipes.Application.Common;
using Recipes.Domain.Enums;
using Recipes.Domain.Primitives;
using Recipes.Domain.Repositories;

namespace Recipes.Application.Recipes.SetMealsPerCook;

public sealed class SetMealsPerCookHandler : IRequestHandler<SetMealsPerCookCommand, ErrorOr<Success>>
{
    private readonly IRecipeRepository _repository;

    public SetMealsPerCookHandler(IRecipeRepository repository)
    {
        _repository = repository;
    }

    public async Task<ErrorOr<Success>> Handle(SetMealsPerCookCommand request, CancellationToken cancellationToken)
    {
        var recipe = await _repository.GetByIdAsync(RecipeId.From(request.RecipeId), cancellationToken);

        if (recipe is null)
            return Error.NotFound("Recipe.NotFound", $"Recipe '{request.RecipeId}' was not found.");

        if (ConflictCheck.IsConflict(
                recipe.MealsPerCook,
                request.MealsPerCook,
                request.ExpectedValue ?? 0,
                request.ExpectedValue.HasValue))
        {
            return ConflictCheck.ConflictError("This setting");
        }

        recipe.SetMealsPerCook(request.MealsPerCook);
        await _repository.SaveChangesAsync(cancellationToken);

        return Result.Success;
    }
}

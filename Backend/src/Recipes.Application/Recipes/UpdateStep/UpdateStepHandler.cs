using ErrorOr;
using MediatR;
using Recipes.Application.Common;
using Recipes.Domain.Primitives;
using Recipes.Domain.Repositories;

namespace Recipes.Application.Recipes.UpdateStep;

public sealed class UpdateStepHandler : IRequestHandler<UpdateStepCommand, ErrorOr<Success>>
{
    private readonly IRecipeRepository _repository;

    public UpdateStepHandler(IRecipeRepository repository)
    {
        _repository = repository;
    }

    public async Task<ErrorOr<Success>> Handle(UpdateStepCommand request, CancellationToken cancellationToken)
    {
        var recipe = await _repository.GetByIdAsync(RecipeId.From(request.RecipeId), cancellationToken);

        if (recipe is null)
            return Error.NotFound("Recipe.NotFound", $"Recipe '{request.RecipeId}' was not found.");

        var stepId = RecipeStepId.From(request.StepId);
        var current = recipe.Steps.SingleOrDefault(s => s.Id == stepId);
        if (current is null)
            return Error.NotFound("Step.NotFound", $"Step '{request.StepId}' was not found.");

        if (ConflictCheck.IsConflict(
                current.Instruction,
                request.Instruction.Trim(),
                request.ExpectedInstruction ?? string.Empty,
                request.ExpectedInstruction is not null))
        {
            return ConflictCheck.ConflictError("The step");
        }

        recipe.UpdateStep(stepId, request.Instruction);
        await _repository.SaveChangesAsync(cancellationToken);

        return Result.Success;
    }
}

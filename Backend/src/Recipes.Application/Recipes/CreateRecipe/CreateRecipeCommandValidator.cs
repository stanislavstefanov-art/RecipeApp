using FluentValidation;

namespace Recipes.Application.Recipes.CreateRecipe;

public sealed class CreateRecipeCommandValidator : AbstractValidator<CreateRecipeCommand>
{
    public CreateRecipeCommandValidator()
    {
        RuleFor(x => x.Name)
            .NotEmpty()
            .MaximumLength(200);

        RuleFor(x => x.HouseholdId)
            .NotEmpty();

        RuleFor(x => x.Id)
            .NotEqual(Guid.Empty)
            .When(x => x.Id.HasValue);
    }
}

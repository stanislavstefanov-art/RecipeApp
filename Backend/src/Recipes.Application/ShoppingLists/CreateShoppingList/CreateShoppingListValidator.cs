using FluentValidation;

namespace Recipes.Application.ShoppingLists.CreateShoppingList;

public sealed class CreateShoppingListValidator : AbstractValidator<CreateShoppingListCommand>
{
    public CreateShoppingListValidator()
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
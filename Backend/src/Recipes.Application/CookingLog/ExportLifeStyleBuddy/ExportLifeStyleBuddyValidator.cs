using FluentValidation;

namespace Recipes.Application.CookingLog.ExportLifeStyleBuddy;

public sealed class ExportLifeStyleBuddyValidator : AbstractValidator<ExportLifeStyleBuddyQuery>
{
    public ExportLifeStyleBuddyValidator()
    {
        RuleFor(x => x.To)
            .GreaterThanOrEqualTo(x => x.From!.Value)
            .When(x => x.From.HasValue && x.To.HasValue)
            .WithMessage("'to' must not be before 'from'.");
    }
}

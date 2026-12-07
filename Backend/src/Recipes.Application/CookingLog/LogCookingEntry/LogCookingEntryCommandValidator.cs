using FluentValidation;

namespace Recipes.Application.CookingLog.LogCookingEntry;

public sealed class LogCookingEntryCommandValidator : AbstractValidator<LogCookingEntryCommand>
{
    public LogCookingEntryCommandValidator()
    {
        RuleFor(x => x.RecipeId).NotEmpty();
        RuleFor(x => x.CookedOn)
            // One day of tolerance: a phone just past local midnight is a day ahead of UTC.
            .LessThanOrEqualTo(_ => DateOnly.FromDateTime(DateTime.UtcNow).AddDays(1))
            .WithMessage("Cooked date cannot be in the future.");
        RuleFor(x => x.Id).NotEqual(Guid.Empty).When(x => x.Id.HasValue);
        RuleFor(x => x.Servings).InclusiveBetween(1, 100);
        RuleFor(x => x.Notes).MaximumLength(500).When(x => x.Notes is not null);
        RuleFor(x => x.PreparedByPersonIds)
            .Must(ids => ids is null || ids.Count <= 20)
            .WithMessage("Cannot record more than 20 preparers.");
        RuleForEach(x => x.PreparedByPersonIds).NotEmpty();
    }
}

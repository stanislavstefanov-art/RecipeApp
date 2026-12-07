using FluentValidation;

namespace Recipes.Application.MealPlans.SyncMealPlans;

public sealed class SyncMealPlansValidator : AbstractValidator<SyncMealPlansQuery>
{
    public const int MaxIds = 200;
    private static readonly TimeSpan AllowedClockSkew = TimeSpan.FromMinutes(5);

    public SyncMealPlansValidator(TimeProvider time)
    {
        RuleFor(x => x.ChangedSince)
            .Must(since => since is null || since <= time.GetUtcNow() + AllowedClockSkew)
            .WithMessage("changedSince must not be in the future.");

        RuleFor(x => x.Ids)
            .Must(ids => ids is null || ids.Count <= MaxIds)
            .WithMessage($"At most {MaxIds} ids per request.");

        RuleForEach(x => x.Ids).NotEmpty();
    }
}

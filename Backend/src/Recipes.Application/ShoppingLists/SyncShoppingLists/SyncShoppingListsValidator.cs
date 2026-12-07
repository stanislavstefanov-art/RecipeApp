using FluentValidation;

namespace Recipes.Application.ShoppingLists.SyncShoppingLists;

public sealed class SyncShoppingListsValidator : AbstractValidator<SyncShoppingListsQuery>
{
    public const int MaxIds = 200;
    private static readonly TimeSpan AllowedClockSkew = TimeSpan.FromMinutes(5);

    public SyncShoppingListsValidator(TimeProvider time)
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

using ErrorOr;

namespace Recipes.Application.Common;

/// <summary>
/// Field-level conflict rule for overwriting edits from offline clients. An edit conflicts only when the client
/// sent the value it saw (<c>expected</c>), the server's current value differs from it, and the change is not
/// already applied. Edits that send no expected value behave as before (last write wins).
/// </summary>
public static class ConflictCheck
{
    public const string ConflictCode = "Recipe.Conflict";

    public static bool IsConflict<T>(T current, T requested, T expected, bool hasExpected)
    {
        if (!hasExpected)
        {
            return false;
        }

        var comparer = EqualityComparer<T>.Default;
        return !comparer.Equals(current, requested) && !comparer.Equals(current, expected);
    }

    public static Error ConflictError(string what)
        => Error.Conflict(ConflictCode, $"{what} was changed by someone else.");
}

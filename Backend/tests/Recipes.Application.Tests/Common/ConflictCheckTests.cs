using FluentAssertions;
using Recipes.Application.Common;

namespace Recipes.Application.Tests.Common;

public sealed class ConflictCheckTests
{
    [Fact]
    public void IsConflict_NoExpectedSent_IsNeverAConflict()
    {
        ConflictCheck.IsConflict("new", "other", expected: "x", hasExpected: false).Should().BeFalse();
    }

    [Fact]
    public void IsConflict_CurrentEqualsExpected_IsNotAConflict()
    {
        ConflictCheck.IsConflict("old", "new", expected: "old", hasExpected: true).Should().BeFalse();
    }

    [Fact]
    public void IsConflict_CurrentAlreadyEqualsRequested_IsNotAConflict()
    {
        // A retry after a lost response: the change is already there.
        ConflictCheck.IsConflict("new", "new", expected: "old", hasExpected: true).Should().BeFalse();
    }

    [Fact]
    public void IsConflict_CurrentDiffersFromExpectedAndRequested_IsAConflict()
    {
        ConflictCheck.IsConflict("theirs", "mine", expected: "old", hasExpected: true).Should().BeTrue();
    }

    [Fact]
    public void IsConflict_WorksForTuples()
    {
        ConflictCheck.IsConflict(("Salt", 1m, "tsp"), ("Salt", 2m, "tsp"), ("Salt", 1m, "tsp"), true)
            .Should().BeFalse();
        ConflictCheck.IsConflict(("Salt", 3m, "tsp"), ("Salt", 2m, "tsp"), ("Salt", 1m, "tsp"), true)
            .Should().BeTrue();
    }

    [Fact]
    public void Error_IsAConflictWithTheSharedCode()
    {
        var error = ConflictCheck.ConflictError("Recipe name");

        error.Type.Should().Be(ErrorOr.ErrorType.Conflict);
        error.Code.Should().Be("Recipe.Conflict");
    }
}

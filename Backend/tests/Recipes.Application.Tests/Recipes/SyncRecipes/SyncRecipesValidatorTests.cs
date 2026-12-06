using FluentAssertions;
using Recipes.Application.Recipes.SyncRecipes;

namespace Recipes.Application.Tests.Recipes.SyncRecipes;

public sealed class SyncRecipesValidatorTests
{
    private static readonly DateTimeOffset Now = new(2026, 12, 6, 12, 0, 0, TimeSpan.Zero);
    private readonly SyncRecipesValidator _validator = new(new FixedTimeProvider(Now));

    [Fact]
    public void Validate_NoParameters_IsValid()
    {
        _validator.Validate(new SyncRecipesQuery(null, null)).IsValid.Should().BeTrue();
    }

    [Fact]
    public void Validate_ChangedSinceWithinSkew_IsValid()
    {
        _validator.Validate(new SyncRecipesQuery(Now.AddMinutes(4), null)).IsValid.Should().BeTrue();
    }

    [Fact]
    public void Validate_ChangedSinceInFuture_IsInvalid()
    {
        _validator.Validate(new SyncRecipesQuery(Now.AddMinutes(10), null)).IsValid.Should().BeFalse();
    }

    [Fact]
    public void Validate_TooManyIds_IsInvalid()
    {
        var ids = Enumerable.Range(0, 201).Select(_ => Guid.NewGuid()).ToList();

        _validator.Validate(new SyncRecipesQuery(null, ids)).IsValid.Should().BeFalse();
    }

    [Fact]
    public void Validate_EmptyGuid_IsInvalid()
    {
        _validator.Validate(new SyncRecipesQuery(null, [Guid.Empty])).IsValid.Should().BeFalse();
    }

    private sealed class FixedTimeProvider(DateTimeOffset now) : TimeProvider
    {
        public override DateTimeOffset GetUtcNow() => now;
    }
}

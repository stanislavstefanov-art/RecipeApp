using FluentAssertions;
using Recipes.Application.Recipes.CreateRecipe;
using Recipes.Application.Tests.Support;
using Recipes.Domain.Entities;
using Recipes.Domain.Primitives;

namespace Recipes.Application.Tests.Recipes.CreateRecipe;

public sealed class CreateRecipeHandlerTests
{
    private readonly HouseholdId _mine = HouseholdId.New();
    private readonly HouseholdId _theirs = HouseholdId.New();

    [Fact]
    public async Task Handle_WithoutClientId_GeneratesAnId()
    {
        var repo = new InMemoryRecipeRepository();
        var handler = new CreateRecipeHandler(repo, new StubCurrentUser(_mine));

        var result = await handler.Handle(new CreateRecipeCommand("Soup", _mine.Value), CancellationToken.None);

        result.IsError.Should().BeFalse();
        result.Value.Id.Should().NotBeEmpty();
        repo.Recipes.Should().ContainSingle();
    }

    [Fact]
    public async Task Handle_WithClientId_CreatesRecipeWithThatId()
    {
        var repo = new InMemoryRecipeRepository();
        var handler = new CreateRecipeHandler(repo, new StubCurrentUser(_mine));
        var id = Guid.NewGuid();

        var result = await handler.Handle(
            new CreateRecipeCommand("Soup", _mine.Value, Id: id), CancellationToken.None);

        result.Value.Id.Should().Be(id);
        repo.Recipes.Single().Id.Value.Should().Be(id);
    }

    [Fact]
    public async Task Handle_ClientIdAlreadyExistsInMyHousehold_ReturnsSameIdWithoutDuplicate()
    {
        var existing = new Recipe("Soup", _mine);
        var repo = new InMemoryRecipeRepository(existing);
        var handler = new CreateRecipeHandler(repo, new StubCurrentUser(_mine));

        var result = await handler.Handle(
            new CreateRecipeCommand("Soup", _mine.Value, Id: existing.Id.Value), CancellationToken.None);

        result.IsError.Should().BeFalse();
        result.Value.Id.Should().Be(existing.Id.Value);
        repo.Recipes.Should().ContainSingle();
        repo.SaveCount.Should().Be(0);
    }

    [Fact]
    public async Task Handle_ClientIdBelongsToAnotherHousehold_ReturnsConflict()
    {
        var foreign = new Recipe("Foreign", _theirs);
        var repo = new InMemoryRecipeRepository(foreign);
        var handler = new CreateRecipeHandler(repo, new StubCurrentUser(_mine));

        var result = await handler.Handle(
            new CreateRecipeCommand("Soup", _mine.Value, Id: foreign.Id.Value), CancellationToken.None);

        result.IsError.Should().BeTrue();
        result.FirstError.Code.Should().Be("Recipe.IdInUse");
        result.FirstError.Type.Should().Be(ErrorOr.ErrorType.Conflict);
    }

    [Fact]
    public async Task Handle_NotAMemberOfTheHousehold_ReturnsForbidden()
    {
        var handler = new CreateRecipeHandler(new InMemoryRecipeRepository(), new StubCurrentUser(_mine));

        var result = await handler.Handle(new CreateRecipeCommand("Soup", _theirs.Value), CancellationToken.None);

        result.FirstError.Type.Should().Be(ErrorOr.ErrorType.Forbidden);
    }
}

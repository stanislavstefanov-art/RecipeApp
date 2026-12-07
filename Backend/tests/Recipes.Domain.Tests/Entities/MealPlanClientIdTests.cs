using FluentAssertions;
using Recipes.Domain.Entities;
using Recipes.Domain.Enums;
using Recipes.Domain.Primitives;

namespace Recipes.Domain.Tests.Entities;

public sealed class MealPlanClientIdTests
{
    private static readonly DateOnly Day = new(2026, 12, 7);

    [Fact]
    public void AddRecipe_WithClientId_UsesIt()
    {
        var plan = new MealPlan("Week", HouseholdId.New());
        var recipe = new Recipe("Soup");
        var mom = new Person("Mom");
        var id = MealPlanEntryId.New();

        plan.AddRecipe(recipe, Day, MealType.Dinner, MealScope.Shared, [(mom.Id, recipe.Id, null, 1m, null)], entryId: id);

        plan.Entries.Should().ContainSingle().Which.Id.Should().Be(id);
    }

    [Fact]
    public void AddRecipe_ReplayedWithSameClientId_IsANoOpEvenThoughTheSlotIsNowTaken()
    {
        var plan = new MealPlan("Week", HouseholdId.New());
        var recipe = new Recipe("Soup");
        var mom = new Person("Mom");
        var id = MealPlanEntryId.New();
        var assignments = new[] { (mom.Id, recipe.Id, (RecipeVariationId?)null, 1m, (string?)null) };

        plan.AddRecipe(recipe, Day, MealType.Dinner, MealScope.Shared, assignments, entryId: id);
        var replay = () => plan.AddRecipe(recipe, Day, MealType.Dinner, MealScope.Shared, assignments, entryId: id);

        replay.Should().NotThrow("the duplicate-slot rule must not turn a harmless replay into a conflict");
        plan.Entries.Should().ContainSingle();
    }

    [Fact]
    public void AddRecipe_AnotherMealForTheSamePersonAndSlot_StillConflicts()
    {
        var plan = new MealPlan("Week", HouseholdId.New());
        var recipe = new Recipe("Soup");
        var mom = new Person("Mom");
        plan.AddRecipe(recipe, Day, MealType.Dinner, MealScope.Shared, [(mom.Id, recipe.Id, null, 1m, null)], entryId: MealPlanEntryId.New());

        var other = () => plan.AddRecipe(recipe, Day, MealType.Dinner, MealScope.Shared, [(mom.Id, recipe.Id, null, 1m, null)], entryId: MealPlanEntryId.New());

        other.Should().Throw<InvalidOperationException>();
    }
}

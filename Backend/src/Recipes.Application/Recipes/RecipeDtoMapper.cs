using Recipes.Application.Recipes.GetRecipe;
using Recipes.Domain.Entities;
using Recipes.Domain.Primitives;

namespace Recipes.Application.Recipes;

/// <summary>Single Recipe → RecipeDto mapping shared by GetRecipe and SyncRecipes so they cannot drift.</summary>
public static class RecipeDtoMapper
{
    public static RecipeDto ToDto(Recipe recipe, UserId currentUserId)
    {
        var ratingDtos = recipe.Ratings
            .OrderByDescending(r => r.CreatedAt)
            .Select(r => new RecipeRatingDto(r.Id.Value, r.UserId.Value, r.Stars, r.Comment, r.CreatedAt, r.UpdatedAt))
            .ToList();
        var myRating = ratingDtos.FirstOrDefault(r => r.UserId == currentUserId.Value);

        return new RecipeDto(
            recipe.Id.Value,
            recipe.Name.Value,
            recipe.Ingredients.Select(i => new IngredientDto(i.Id.Value, i.Name, i.Quantity, i.Unit)).ToList(),
            recipe.Steps.OrderBy(s => s.Order).Select(s => new RecipeStepDto(s.Id.Value, s.Order, s.Instruction)).ToList(),
            recipe.AverageStars,
            recipe.RatingCount,
            ratingDtos,
            myRating,
            recipe.ImageUrl,
            recipe.Difficulty.HasValue ? (int)recipe.Difficulty.Value : null,
            (int)recipe.RecipeType,
            (int)recipe.Origin,
            recipe.MealsPerCook,
            recipe.AppropriateForMealTypes.Select(m => (int)m).ToList(),
            (int)recipe.Seasonality,
            recipe.UpdatedAt,
            recipe.Version,
            recipe.HouseholdId?.Value,
            recipe.IsImported);
    }
}

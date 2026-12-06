using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.ChangeTracking;
using Recipes.Domain.Entities;
using Recipes.Domain.Primitives;

namespace Recipes.Infrastructure.Persistence;

/// <summary>
/// Stamps <see cref="Recipe.UpdatedAt"/> and <see cref="Recipe.Version"/> on every recipe whose
/// aggregate (the recipe itself or any child) changed in this SaveChanges. Feeds the mobile sync.
/// </summary>
internal static class RecipeSyncFieldsStamper
{
    public static void Stamp(ChangeTracker tracker, DateTimeOffset now)
    {
        var entries = tracker.Entries().ToList();
        var touched = new HashSet<RecipeId>();

        foreach (var entry in entries)
        {
            if (entry.State is not (EntityState.Added or EntityState.Modified or EntityState.Deleted))
            {
                continue;
            }

            switch (entry.Entity)
            {
                case Recipe recipe when entry.State != EntityState.Deleted:
                    touched.Add(recipe.Id);
                    break;
                case RecipeIngredient ingredient:
                    touched.Add(ingredient.RecipeId);
                    break;
                case RecipeStep step:
                    touched.Add(step.RecipeId);
                    break;
                case RecipeRating rating:
                    touched.Add(rating.RecipeId);
                    break;
                case RecipeVariation variation:
                    touched.Add(variation.RecipeId);
                    break;
                case RecipeVariationIngredientOverride ingredientOverride:
                    var owner = entries
                        .Select(e => e.Entity)
                        .OfType<RecipeVariation>()
                        .FirstOrDefault(v => v.Id == ingredientOverride.RecipeVariationId);
                    if (owner is not null)
                    {
                        touched.Add(owner.RecipeId);
                    }
                    break;
            }
        }

        if (touched.Count == 0)
        {
            return;
        }

        foreach (var entry in tracker.Entries<Recipe>().ToList())
        {
            if (entry.State == EntityState.Deleted || !touched.Contains(entry.Entity.Id))
            {
                continue;
            }

            entry.Property(r => r.UpdatedAt).CurrentValue = now;
            entry.Property(r => r.Version).CurrentValue = entry.State == EntityState.Added
                ? 1
                : entry.Property(r => r.Version).OriginalValue + 1;
        }
    }
}

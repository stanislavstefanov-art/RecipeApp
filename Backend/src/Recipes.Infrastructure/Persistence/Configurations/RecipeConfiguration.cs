using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;
using Recipes.Domain.Entities;
using Recipes.Domain.Enums;
using Recipes.Domain.Primitives;

namespace Recipes.Infrastructure.Persistence.Configurations;

public sealed class RecipeConfiguration : IEntityTypeConfiguration<Recipe>
{
    public void Configure(EntityTypeBuilder<Recipe> builder)
    {
        builder.ToTable("Recipes");

        builder.HasKey(r => r.Id);

        builder.Property(r => r.Id)
            .HasConversion(
                id => id.Value,
                value => RecipeId.From(value))
            .ValueGeneratedNever();

        builder.Property(r => r.Name)
            .HasConversion(
                name => name.Value,
                value => new RecipeName(value))
            .IsRequired()
            .HasMaxLength(200);

        builder.Property(r => r.HouseholdId)
            .HasConversion(
                id => id.HasValue ? id.Value.Value : (Guid?)null,
                value => value.HasValue ? HouseholdId.From(value.Value) : null)
            .IsRequired(false);

        builder.Property(r => r.RecipeType)
            .HasConversion<int>()
            .IsRequired()
            .HasDefaultValue(RecipeType.MainDish);

        builder.Property(r => r.Origin)
            .HasConversion<int>()
            .IsRequired()
            .HasDefaultValue(RecipeOrigin.Home);

        builder.Property(r => r.MealsPerCook)
            .IsRequired()
            .HasDefaultValue(1);

        builder.Property<string>("_appropriateForMealTypes")
            .HasField("_appropriateForMealTypes")
            .UsePropertyAccessMode(PropertyAccessMode.Field)
            .HasColumnName("AppropriateForMealTypes")
            .IsRequired()
            .HasDefaultValue("")
            .HasMaxLength(20);

        builder.Property(r => r.Difficulty)
            .HasConversion<int?>()
            .IsRequired(false);

        builder.Property(r => r.IsImported)
            .IsRequired()
            .HasDefaultValue(false);

        builder.Property(r => r.Seasonality)
            .HasConversion<int>()
            .IsRequired()
            .HasDefaultValue(Season.AllYear);

        builder.Property(r => r.ImageUrl)
            .IsRequired(false)
            .HasMaxLength(2048);

        builder.Property(r => r.UpdatedAt)
            .IsRequired()
            .HasDefaultValueSql("SYSDATETIMEOFFSET()");

        builder.Property(r => r.Version)
            .IsRequired()
            .HasDefaultValue(1);

        builder.HasIndex(r => r.UpdatedAt);

        builder.HasIndex(r => r.HouseholdId)
            .HasFilter("[HouseholdId] IS NOT NULL");

        builder.HasMany(r => r.Ingredients)
            .WithOne()
            .HasForeignKey(i => i.RecipeId)
            .OnDelete(DeleteBehavior.Cascade);

        builder.HasMany(r => r.Variations)
            .WithOne()
            .HasForeignKey(v => v.RecipeId)
            .OnDelete(DeleteBehavior.Cascade);    

        builder.HasMany(r => r.Steps)
            .WithOne()
            .HasForeignKey(s => s.RecipeId)
            .OnDelete(DeleteBehavior.Cascade);

        builder.HasMany(r => r.Ratings)
            .WithOne()
            .HasForeignKey(r => r.RecipeId)
            .OnDelete(DeleteBehavior.Cascade);
    }
}


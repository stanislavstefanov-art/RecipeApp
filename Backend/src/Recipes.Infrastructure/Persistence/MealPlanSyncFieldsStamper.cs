using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.ChangeTracking;
using Recipes.Domain.Entities;
using Recipes.Domain.Primitives;

namespace Recipes.Infrastructure.Persistence;

/// <summary>
/// Stamps <see cref="MealPlan.UpdatedAt"/> on every plan whose aggregate (the plan, an entry or a person assignment)
/// changed in this SaveChanges. Feeds the mobile sync. A deleted plan is not stamped: the client sees it vanish from the
/// live ids.
/// </summary>
internal static class MealPlanSyncFieldsStamper
{
    public static void Stamp(ChangeTracker tracker, DateTimeOffset now)
    {
        var entries = tracker.Entries().ToList();
        var touched = new HashSet<MealPlanId>();

        foreach (var entry in entries)
        {
            if (entry.State is not (EntityState.Added or EntityState.Modified or EntityState.Deleted))
            {
                continue;
            }

            switch (entry.Entity)
            {
                case MealPlan plan when entry.State != EntityState.Deleted:
                    touched.Add(plan.Id);
                    break;
                case MealPlanEntry planEntry:
                    touched.Add(planEntry.MealPlanId);
                    break;
                case MealPlanPersonAssignment assignment:
                    var owner = entries
                        .Select(e => e.Entity)
                        .OfType<MealPlanEntry>()
                        .FirstOrDefault(e => e.Id == assignment.MealPlanEntryId);
                    if (owner is not null)
                    {
                        touched.Add(owner.MealPlanId);
                    }
                    break;
            }
        }

        if (touched.Count == 0)
        {
            return;
        }

        foreach (var entry in tracker.Entries<MealPlan>().ToList())
        {
            if (entry.State == EntityState.Deleted || !touched.Contains(entry.Entity.Id))
            {
                continue;
            }

            entry.Property(p => p.UpdatedAt).CurrentValue = now;
        }
    }
}

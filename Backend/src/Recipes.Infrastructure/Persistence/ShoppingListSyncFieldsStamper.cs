using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.ChangeTracking;
using Recipes.Domain.Entities;
using Recipes.Domain.Primitives;

namespace Recipes.Infrastructure.Persistence;

/// <summary>
/// Stamps <see cref="ShoppingList.UpdatedAt"/> on every list whose aggregate (the list itself or any item) changed in
/// this SaveChanges. Feeds the mobile sync. A deleted list is not stamped: the client sees it vanish from the live ids.
/// </summary>
internal static class ShoppingListSyncFieldsStamper
{
    public static void Stamp(ChangeTracker tracker, DateTimeOffset now)
    {
        var entries = tracker.Entries().ToList();
        var touched = new HashSet<ShoppingListId>();

        foreach (var entry in entries)
        {
            if (entry.State is not (EntityState.Added or EntityState.Modified or EntityState.Deleted))
            {
                continue;
            }

            switch (entry.Entity)
            {
                case ShoppingList list when entry.State != EntityState.Deleted:
                    touched.Add(list.Id);
                    break;
                case ShoppingListItem item:
                    touched.Add(item.ShoppingListId);
                    break;
                case ShoppingListItemSource source:
                    var owner = entries
                        .Select(e => e.Entity)
                        .OfType<ShoppingListItem>()
                        .FirstOrDefault(i => i.Id == source.ShoppingListItemId);
                    if (owner is not null)
                    {
                        touched.Add(owner.ShoppingListId);
                    }
                    break;
            }
        }

        if (touched.Count == 0)
        {
            return;
        }

        foreach (var entry in tracker.Entries<ShoppingList>().ToList())
        {
            if (entry.State == EntityState.Deleted || !touched.Contains(entry.Entity.Id))
            {
                continue;
            }

            entry.Property(l => l.UpdatedAt).CurrentValue = now;
        }
    }
}

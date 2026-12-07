using ErrorOr;
using MediatR;

namespace Recipes.Application.ShoppingLists.CreateShoppingList;

/// <param name="Id">Client-supplied id for a list created offline; replaying the same create is a no-op.</param>
public sealed record CreateShoppingListCommand(string Name, Guid HouseholdId, Guid? Id = null) : IRequest<ErrorOr<CreateShoppingListResponse>>;
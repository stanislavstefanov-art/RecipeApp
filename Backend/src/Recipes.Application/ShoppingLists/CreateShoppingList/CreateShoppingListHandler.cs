using ErrorOr;
using MediatR;
using Recipes.Application.Common;
using Recipes.Domain.Entities;
using Recipes.Domain.Primitives;
using Recipes.Domain.Repositories;

namespace Recipes.Application.ShoppingLists.CreateShoppingList;

public sealed class CreateShoppingListHandler
    : IRequestHandler<CreateShoppingListCommand, ErrorOr<CreateShoppingListResponse>>
{
    private readonly IShoppingListRepository _shoppingListRepository;
    private readonly IShoppingListSyncReader _syncReader;
    private readonly ICurrentUser _currentUser;

    public CreateShoppingListHandler(
        IShoppingListRepository shoppingListRepository,
        IShoppingListSyncReader syncReader,
        ICurrentUser currentUser)
    {
        _shoppingListRepository = shoppingListRepository;
        _syncReader = syncReader;
        _currentUser = currentUser;
    }

    public async Task<ErrorOr<CreateShoppingListResponse>> Handle(
        CreateShoppingListCommand request,
        CancellationToken cancellationToken)
    {
        var householdId = HouseholdId.From(request.HouseholdId);
        var memberIds = await _currentUser.GetHouseholdIdsAsync(cancellationToken);

        if (!memberIds.Contains(householdId))
        {
            return Error.Forbidden("ShoppingList.HouseholdAccessDenied", "You are not a member of the specified household.");
        }

        ShoppingListId? clientId = request.Id is { } raw ? ShoppingListId.From(raw) : null;
        if (clientId is { } id)
        {
            var existing = await _syncReader.FindAsync(id, cancellationToken);
            if (existing is not null)
            {
                // The same offline create arriving twice is fine; someone else's list with this id is not.
                return existing.HouseholdId == householdId
                    ? new CreateShoppingListResponse(id.Value, request.Name.Trim())
                    : Error.Conflict("ShoppingList.IdInUse", "A shopping list with this id already exists.");
            }
        }

        var shoppingList = new ShoppingList(request.Name, householdId, clientId);

        await _shoppingListRepository.AddAsync(shoppingList, cancellationToken);
        await _shoppingListRepository.SaveChangesAsync(cancellationToken);

        return new CreateShoppingListResponse(
            shoppingList.Id.Value,
            shoppingList.Name);
    }
}
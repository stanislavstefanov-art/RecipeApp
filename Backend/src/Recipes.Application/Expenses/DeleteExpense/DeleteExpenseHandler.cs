using ErrorOr;
using MediatR;
using Recipes.Application.Common;
using Recipes.Domain.Primitives;
using Recipes.Domain.Repositories;

namespace Recipes.Application.Expenses.DeleteExpense;

public sealed class DeleteExpenseHandler : IRequestHandler<DeleteExpenseCommand, ErrorOr<Deleted>>
{
    private readonly IExpenseRepository _repository;
    private readonly ICurrentUser _currentUser;

    public DeleteExpenseHandler(IExpenseRepository repository, ICurrentUser currentUser)
    {
        _repository = repository;
        _currentUser = currentUser;
    }

    public async Task<ErrorOr<Deleted>> Handle(DeleteExpenseCommand request, CancellationToken cancellationToken)
    {
        var id = ExpenseId.From(request.Id);
        var entity = await _repository.GetByIdAsync(id, cancellationToken);

        // Only the household's members may delete its expenses; anyone else sees it as not found.
        if (entity is not null && entity.HouseholdId is { } householdId
            && !(await _currentUser.GetHouseholdIdsAsync(cancellationToken)).Contains(householdId))
            entity = null;

        if (entity is null)
            return Error.NotFound("Expense.NotFound", $"Expense '{request.Id}' was not found.");

        _repository.Remove(entity);
        await _repository.SaveChangesAsync(cancellationToken);

        return Result.Deleted;
    }
}

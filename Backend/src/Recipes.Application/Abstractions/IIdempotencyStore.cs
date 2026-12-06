namespace Recipes.Application.Abstractions;

/// <summary>A stored answer to a request that carried an Idempotency-Key.</summary>
public sealed record IdempotentResponse(string Method, string Path, int StatusCode, string? ContentType, string? Body);

/// <summary>
/// Remembers the answers to POST requests sent with an Idempotency-Key so that a retry after a lost response
/// replays the answer instead of repeating the action. Records expire after 30 days.
/// </summary>
public interface IIdempotencyStore
{
    Task<IdempotentResponse?> FindAsync(Guid userId, string key, CancellationToken cancellationToken);

    /// <summary>Stores the answer (first writer wins) and opportunistically deletes expired records.</summary>
    Task SaveAsync(Guid userId, string key, IdempotentResponse response, CancellationToken cancellationToken);
}

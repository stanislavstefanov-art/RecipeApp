using Microsoft.EntityFrameworkCore;
using Recipes.Application.Abstractions;

namespace Recipes.Infrastructure.Persistence;

public sealed class IdempotencyStore : IIdempotencyStore
{
    public static readonly TimeSpan Retention = TimeSpan.FromDays(30);
    private const int PurgeBatchSize = 100;

    private readonly RecipesDbContext _db;
    private readonly TimeProvider _time;

    public IdempotencyStore(RecipesDbContext db, TimeProvider time)
    {
        _db = db;
        _time = time;
    }

    public async Task<IdempotentResponse?> FindAsync(Guid userId, string key, CancellationToken cancellationToken)
    {
        var record = await _db.IdempotencyRecords
            .AsNoTracking()
            .FirstOrDefaultAsync(r => r.UserId == userId && r.Key == key, cancellationToken);

        return record is null
            ? null
            : new IdempotentResponse(record.Method, record.Path, record.StatusCode, record.ContentType, record.Body);
    }

    public async Task SaveAsync(
        Guid userId, string key, IdempotentResponse response, CancellationToken cancellationToken)
    {
        if (await _db.IdempotencyRecords.AnyAsync(r => r.UserId == userId && r.Key == key, cancellationToken))
        {
            return; // First writer wins.
        }

        var now = _time.GetUtcNow();
        var cutoff = now - Retention;

        // Cleanup rides on normal writes (a timer job would wake the free-tier database on its own).
        var expired = await _db.IdempotencyRecords
            .Where(r => r.CreatedAt < cutoff)
            .Take(PurgeBatchSize)
            .ToListAsync(cancellationToken);
        _db.IdempotencyRecords.RemoveRange(expired);

        _db.IdempotencyRecords.Add(new IdempotencyRecord
        {
            UserId = userId,
            Key = key,
            Method = response.Method,
            Path = response.Path,
            StatusCode = response.StatusCode,
            ContentType = response.ContentType,
            Body = response.Body,
            CreatedAt = now,
        });

        try
        {
            await _db.SaveChangesAsync(cancellationToken);
        }
        catch (DbUpdateException)
        {
            // A concurrent request stored the same key first; its answer wins.
        }
    }
}

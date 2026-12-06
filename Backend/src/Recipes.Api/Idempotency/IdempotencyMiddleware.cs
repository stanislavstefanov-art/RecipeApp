using System.Security.Claims;
using System.Text;
using Recipes.Application.Abstractions;

namespace Recipes.Api.Idempotency;

/// <summary>
/// Replays the stored answer when a POST is retried with the same <c>Idempotency-Key</c>. Requests without the
/// header (all web traffic) pass through untouched.
/// </summary>
public sealed class IdempotencyMiddleware
{
    public const string HeaderName = "Idempotency-Key";
    public const string ReplayedHeaderName = "Idempotency-Replayed";
    public const int MaxKeyLength = 100;
    private const int MaxStoredBodyBytes = 60 * 1024;

    private readonly RequestDelegate _next;

    public IdempotencyMiddleware(RequestDelegate next) => _next = next;

    public async Task InvokeAsync(HttpContext context, IIdempotencyStore store)
    {
        if (!HttpMethods.IsPost(context.Request.Method)
            || !context.Request.Headers.TryGetValue(HeaderName, out var header)
            || context.User.Identity?.IsAuthenticated != true
            || !TryGetUserId(context.User, out var userId))
        {
            await _next(context);
            return;
        }

        var key = header.ToString();
        if (key.Length is 0 or > MaxKeyLength)
        {
            await WriteProblemAsync(context, StatusCodes.Status400BadRequest,
                $"The {HeaderName} header must be 1 to {MaxKeyLength} characters.");
            return;
        }

        var method = context.Request.Method;
        var path = context.Request.Path.Value ?? string.Empty;
        var cancellationToken = context.RequestAborted;

        var stored = await store.FindAsync(userId, key, cancellationToken);
        if (stored is not null)
        {
            if (!string.Equals(stored.Method, method, StringComparison.Ordinal)
                || !string.Equals(stored.Path, path, StringComparison.Ordinal))
            {
                await WriteProblemAsync(context, StatusCodes.Status422UnprocessableEntity,
                    $"This {HeaderName} was already used for a different request.");
                return;
            }

            await ReplayAsync(context, stored);
            return;
        }

        var original = context.Response.Body;
        await using var buffer = new MemoryStream();
        context.Response.Body = buffer;
        try
        {
            await _next(context);
        }
        finally
        {
            context.Response.Body = original;
        }

        buffer.Position = 0;
        await buffer.CopyToAsync(original, cancellationToken);

        var status = context.Response.StatusCode;
        if (status is >= 200 and < 300 && buffer.Length <= MaxStoredBodyBytes)
        {
            var body = buffer.Length == 0 ? null : Encoding.UTF8.GetString(buffer.ToArray());
            await store.SaveAsync(
                userId,
                key,
                new IdempotentResponse(method, path, status, context.Response.ContentType, body),
                cancellationToken);
        }
    }

    private static async Task ReplayAsync(HttpContext context, IdempotentResponse stored)
    {
        context.Response.StatusCode = stored.StatusCode;
        context.Response.Headers[ReplayedHeaderName] = "true";
        if (stored.ContentType is not null)
        {
            context.Response.ContentType = stored.ContentType;
        }

        if (stored.Body is not null)
        {
            await context.Response.WriteAsync(stored.Body, Encoding.UTF8);
        }
    }

    private static async Task WriteProblemAsync(HttpContext context, int status, string detail)
    {
        context.Response.StatusCode = status;
        context.Response.ContentType = "application/problem+json";
        var json = $"{{\"status\":{status},\"detail\":{System.Text.Json.JsonSerializer.Serialize(detail)}}}";
        await context.Response.WriteAsync(json, Encoding.UTF8);
    }

    private static bool TryGetUserId(ClaimsPrincipal user, out Guid userId)
    {
        var sub = user.FindFirstValue(ClaimTypes.NameIdentifier) ?? user.FindFirstValue("sub");
        return Guid.TryParse(sub, out userId);
    }
}

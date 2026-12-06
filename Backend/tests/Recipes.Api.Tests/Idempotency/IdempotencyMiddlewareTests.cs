using System.Security.Claims;
using System.Text;
using FluentAssertions;
using Microsoft.AspNetCore.Http;
using Recipes.Api.Idempotency;
using Recipes.Application.Abstractions;

namespace Recipes.Api.Tests.Idempotency;

public sealed class IdempotencyMiddlewareTests
{
    private readonly Guid _user = Guid.NewGuid();
    private readonly FakeStore _store = new();

    private (IdempotencyMiddleware middleware, int[] calls) Create(int status = 204, string? body = null)
    {
        var calls = new int[1];
        var middleware = new IdempotencyMiddleware(async ctx =>
        {
            calls[0]++;
            ctx.Response.StatusCode = status;
            if (body is not null)
            {
                ctx.Response.ContentType = "application/json";
                await ctx.Response.WriteAsync(body);
            }
        });
        return (middleware, calls);
    }

    private DefaultHttpContext Context(string method = "POST", string path = "/api/x", string? key = "k1", bool authenticated = true)
    {
        var ctx = new DefaultHttpContext();
        ctx.Request.Method = method;
        ctx.Request.Path = path;
        if (key is not null)
        {
            ctx.Request.Headers["Idempotency-Key"] = key;
        }
        if (authenticated)
        {
            ctx.User = new ClaimsPrincipal(new ClaimsIdentity(
                [new Claim(ClaimTypes.NameIdentifier, _user.ToString())], "test"));
        }
        ctx.Response.Body = new MemoryStream();
        return ctx;
    }

    private static string ReadBody(HttpContext ctx)
    {
        ctx.Response.Body.Position = 0;
        return new StreamReader(ctx.Response.Body, Encoding.UTF8).ReadToEnd();
    }

    [Fact]
    public async Task NoHeader_PassesThroughAndStoresNothing()
    {
        var (middleware, calls) = Create();

        await middleware.InvokeAsync(Context(key: null), _store);

        calls[0].Should().Be(1);
        _store.Saved.Should().BeEmpty();
    }

    [Fact]
    public async Task NonPost_IgnoresTheHeader()
    {
        var (middleware, calls) = Create();

        await middleware.InvokeAsync(Context(method: "PUT"), _store);

        calls[0].Should().Be(1);
        _store.Saved.Should().BeEmpty();
    }

    [Fact]
    public async Task Anonymous_PassesThrough()
    {
        var (middleware, calls) = Create();

        await middleware.InvokeAsync(Context(authenticated: false), _store);

        calls[0].Should().Be(1);
        _store.Saved.Should().BeEmpty();
    }

    [Fact]
    public async Task FirstRequest_RunsAndStoresA2xxResponse()
    {
        var (middleware, calls) = Create(status: 201, body: "{\"id\":7}");
        var ctx = Context();

        await middleware.InvokeAsync(ctx, _store);

        calls[0].Should().Be(1);
        ctx.Response.StatusCode.Should().Be(201);
        ReadBody(ctx).Should().Be("{\"id\":7}");
        _store.Saved.Should().ContainSingle().Which.Value.StatusCode.Should().Be(201);
    }

    [Fact]
    public async Task Retry_ReplaysTheStoredResponseWithoutRunningTheEndpoint()
    {
        var (middleware, calls) = Create(status: 201, body: "{\"id\":7}");
        await middleware.InvokeAsync(Context(), _store);

        var retry = Context();
        await middleware.InvokeAsync(retry, _store);

        calls[0].Should().Be(1);
        retry.Response.StatusCode.Should().Be(201);
        ReadBody(retry).Should().Be("{\"id\":7}");
        retry.Response.Headers["Idempotency-Replayed"].ToString().Should().Be("true");
    }

    [Fact]
    public async Task SameKeyOnAnotherPath_Returns422AndDoesNotRun()
    {
        var (middleware, calls) = Create();
        await middleware.InvokeAsync(Context(path: "/api/a"), _store);

        var other = Context(path: "/api/b");
        await middleware.InvokeAsync(other, _store);

        calls[0].Should().Be(1);
        other.Response.StatusCode.Should().Be(422);
    }

    [Fact]
    public async Task ErrorResponses_AreNotStored()
    {
        var (middleware, calls) = Create(status: 409);

        await middleware.InvokeAsync(Context(), _store);
        await middleware.InvokeAsync(Context(), _store);

        calls[0].Should().Be(2);
        _store.Saved.Should().BeEmpty();
    }

    [Fact]
    public async Task OverlongKey_Returns400()
    {
        var (middleware, calls) = Create();
        var ctx = Context(key: new string('k', 101));

        await middleware.InvokeAsync(ctx, _store);

        calls[0].Should().Be(0);
        ctx.Response.StatusCode.Should().Be(400);
    }

    private sealed class FakeStore : IIdempotencyStore
    {
        public Dictionary<(Guid, string), IdempotentResponse> Saved { get; } = [];

        public Task<IdempotentResponse?> FindAsync(Guid userId, string key, CancellationToken cancellationToken)
            => Task.FromResult(Saved.GetValueOrDefault((userId, key)));

        public Task SaveAsync(Guid userId, string key, IdempotentResponse response, CancellationToken cancellationToken)
        {
            Saved[(userId, key)] = response;
            return Task.CompletedTask;
        }
    }
}

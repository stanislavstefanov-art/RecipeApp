using MediatR;
using Microsoft.AspNetCore.Mvc;
using Recipes.Api.Extensions;
using Recipes.Application.CookingLog.DeleteCookingEntry;
using Recipes.Application.CookingLog.ExportLifeStyleBuddy;
using Recipes.Application.CookingLog.GetRecipeCookingHistory;
using Recipes.Application.CookingLog.GetRecipeCookingStats;
using Recipes.Application.CookingLog.LogCookingEntry;
using Recipes.Application.CookingLog.SyncCookingLog;

namespace Recipes.Api.Endpoints;

public static class CookingLogEndpoints
{
    public static IEndpointRouteBuilder MapCookingLogEndpoints(this IEndpointRouteBuilder app)
    {
        var group = app.MapGroup("/api/cooking-log")
            .WithTags("CookingLog")
            .RequireAuthorization();

        group.MapPost("/", async (LogCookingEntryRequest request, ISender sender, CancellationToken ct) =>
        {
            var result = await sender.Send(
                new LogCookingEntryCommand(request.RecipeId, request.CookedOn, request.Servings, request.Notes, request.PreparedByPersonIds, request.Id), ct);
            return result.ToHttpResult(dto => Results.Created($"/api/cooking-log/{dto.Id}", dto));
        });

        group.MapDelete("/{id:guid}", async (Guid id, ISender sender, CancellationToken ct) =>
        {
            var result = await sender.Send(new DeleteCookingEntryCommand(id), ct);
            return result.ToHttpResult(_ => Results.NoContent());
        });

        group.MapGet("/recipe/{recipeId:guid}", async (Guid recipeId, ISender sender, CancellationToken ct) =>
        {
            var result = await sender.Send(new GetRecipeCookingHistoryQuery(recipeId), ct);
            return result.ToHttpResult(list => Results.Ok(list));
        });

        group.MapGet("/sync", async (DateTimeOffset? changedSince, [FromQuery] Guid[]? ids, ISender sender, CancellationToken ct) =>
        {
            var result = await sender.Send(new SyncCookingLogQuery(changedSince, ids), ct);
            return result.ToHttpResult(sync => Results.Ok(sync));
        });

        group.MapGet("/export/lifestylebuddy", async (DateOnly? from, DateOnly? to, ISender sender, CancellationToken ct) =>
        {
            var result = await sender.Send(new ExportLifeStyleBuddyQuery(from, to), ct);
            return result.ToHttpResult(events => Results.Json(events));
        });

        group.MapGet("/stats", async (ISender sender, CancellationToken ct) =>
        {
            var result = await sender.Send(new GetRecipeCookingStatsQuery(), ct);
            return result.ToHttpResult(stats => Results.Ok(stats));
        });

        return app;
    }
}

file sealed record LogCookingEntryRequest(
    Guid RecipeId,
    DateOnly CookedOn,
    int Servings,
    string? Notes,
    IReadOnlyList<Guid>? PreparedByPersonIds = null,
    Guid? Id = null);

using MediatR;
using Recipes.Api.Extensions;
using Recipes.Application.ReferenceData.GetReferenceData;

namespace Recipes.Api.Endpoints;

public static class ReferenceDataEndpoints
{
    public static IEndpointRouteBuilder MapReferenceDataEndpoints(this IEndpointRouteBuilder app)
    {
        var group = app.MapGroup("/api/reference-data")
            .WithTags("ReferenceData")
            .RequireAuthorization();

        // Households, their people and the product names in one small snapshot, for the mobile app's offline copy.
        group.MapGet("/", async (ISender sender, CancellationToken ct) =>
        {
            var result = await sender.Send(new GetReferenceDataQuery(), ct);
            return result.ToHttpResult(data => Results.Ok(data));
        });

        return app;
    }
}

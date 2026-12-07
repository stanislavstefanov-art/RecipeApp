using ErrorOr;
using MediatR;

namespace Recipes.Application.CookingLog.ExportLifeStyleBuddy;

/// <summary>
/// The signed-in user's cooking log as a LifeStyleBuddy activity-exchange file (Docs/exchange-format). On demand,
/// one way, no callback: exporting and importing the same range twice double-counts it in LifeStyleBuddy.
/// </summary>
public sealed record ExportLifeStyleBuddyQuery(DateOnly? From, DateOnly? To)
    : IRequest<ErrorOr<IReadOnlyList<LifeStyleBuddyEventDto>>>;

/// <summary>One event of the exchange format. Property names are the format's (camelCase on the wire).</summary>
public sealed record LifeStyleBuddyEventDto(
    string Timestamp,
    string Category,
    string Attribute,
    string Title,
    IReadOnlyDictionary<string, object> Attributes);

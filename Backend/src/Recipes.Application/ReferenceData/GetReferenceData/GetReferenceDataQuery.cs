using ErrorOr;
using MediatR;

namespace Recipes.Application.ReferenceData.GetReferenceData;

/// <summary>
/// Everything a phone needs to know about the signed-in user's households, the people in them and the product names, in
/// one snapshot. This data is small and changes rarely, so the phone replaces its copy on every sync instead of tracking
/// changes (no watermark, no migration).
/// </summary>
public sealed record GetReferenceDataQuery : IRequest<ErrorOr<ReferenceDataDto>>;

public sealed record ReferenceDataDto(
    DateTimeOffset ServerTime,
    IReadOnlyList<ReferenceHouseholdDto> Households,
    IReadOnlyList<ReferencePersonDto> Persons,
    IReadOnlyList<ReferenceProductDto> Products);

public sealed record ReferenceHouseholdDto(Guid Id, string Name, IReadOnlyList<Guid> PersonIds);

public sealed record ReferencePersonDto(
    Guid Id,
    string Name,
    IReadOnlyList<int> DietaryPreferences,
    IReadOnlyList<int> HealthConcerns,
    string? Notes,
    DateOnly? DateOfBirth,
    int? Gender);

public sealed record ReferenceProductDto(Guid Id, string Name);

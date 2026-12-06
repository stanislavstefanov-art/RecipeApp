using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace Recipes.Infrastructure.Persistence.Configurations;

public sealed class IdempotencyRecordConfiguration : IEntityTypeConfiguration<IdempotencyRecord>
{
    public void Configure(EntityTypeBuilder<IdempotencyRecord> builder)
    {
        builder.ToTable("IdempotencyRecords");

        builder.HasKey(r => new { r.UserId, r.Key });

        builder.Property(r => r.Key).IsRequired().HasMaxLength(100);
        builder.Property(r => r.Method).IsRequired().HasMaxLength(10);
        builder.Property(r => r.Path).IsRequired().HasMaxLength(400);
        builder.Property(r => r.ContentType).HasMaxLength(100);
        builder.Property(r => r.Body).HasMaxLength(65536);

        builder.HasIndex(r => r.CreatedAt);
    }
}

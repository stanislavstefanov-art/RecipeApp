using System.Text;
using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.EntityFrameworkCore;
using Microsoft.IdentityModel.Tokens;
using Recipes.Api.Auth;
using Recipes.Api.Endpoints;
using Recipes.Application;
using Recipes.Application.Behaviors;
using Recipes.Application.Common;
using Recipes.Application.Common.Auth;
using Recipes.Infrastructure;
using Recipes.Infrastructure.Persistence;

var builder = WebApplication.CreateBuilder(args);

builder.Services.AddEndpointsApiExplorer();
builder.Services.AddSwaggerGen();

var additionalOrigins = builder.Configuration
    .GetSection("Cors:AllowedOrigins")
    .Get<string[]>() ?? [];

builder.Services.AddCors(options =>
{
    options.AddPolicy("Frontend", policy =>
        policy
            .WithOrigins([
                "http://localhost:5173",
                "http://localhost:4200",
                .. additionalOrigins
            ])
            .AllowAnyHeader()
            .AllowAnyMethod());
});

builder.Services.AddProblemDetails();

var appInsightsConnectionString = builder.Configuration["APPLICATIONINSIGHTS_CONNECTION_STRING"]
    ?? builder.Configuration["ApplicationInsights:ConnectionString"];
if (!string.IsNullOrWhiteSpace(appInsightsConnectionString))
{
    builder.Services.AddApplicationInsightsTelemetry();
}

builder.Services.Configure<JwtOptions>(builder.Configuration.GetSection("Jwt"));
builder.Services.Configure<EntraOptions>(builder.Configuration.GetSection("Entra"));
builder.Services.AddSingleton<IPasswordHasher, Pbkdf2PasswordHasher>();
builder.Services.AddSingleton<IJwtIssuer, JwtIssuer>();
builder.Services.AddSingleton<IEntraTokenValidator, EntraTokenValidator>();

var jwtSection = builder.Configuration.GetSection("Jwt");
var signingKey = jwtSection["SigningKey"] ?? string.Empty;

builder.Services.AddAuthentication(JwtBearerDefaults.AuthenticationScheme)
    .AddJwtBearer(options =>
    {
        options.TokenValidationParameters = new TokenValidationParameters
        {
            ValidateIssuer = true,
            ValidateAudience = true,
            ValidateLifetime = true,
            ValidateIssuerSigningKey = true,
            ValidIssuer = jwtSection["Issuer"] ?? "RecipesApp",
            ValidAudience = jwtSection["Audience"] ?? "RecipesApp",
            IssuerSigningKey = new SymmetricSecurityKey(Encoding.UTF8.GetBytes(signingKey)),
        };
    });

builder.Services.AddAuthorization();

builder.Services.AddHttpContextAccessor();
builder.Services.AddMemoryCache();
builder.Services.AddScoped<ICurrentUser, CurrentUser>();

builder.Services.AddApplication();
builder.Services.AddInfrastructure(builder.Configuration);

builder.Services.AddMediatR(cfg =>
{
    cfg.RegisterServicesFromAssemblyContaining<Recipes.Application.Recipes.CreateRecipe.CreateRecipeCommand>();
    cfg.AddOpenBehavior(typeof(ValidationBehavior<,>));
});

builder.Services.AddHealthChecks();

var app = builder.Build();

app.UseExceptionHandler();
app.UseStatusCodePages();

{
    const int maxAttempts = 8;
    for (var attempt = 1; attempt <= maxAttempts; attempt++)
    {
        try
        {
            using var scope = app.Services.CreateScope();
            var db = scope.ServiceProvider.GetRequiredService<RecipesDbContext>();
            if (db.Database.IsRelational())
                await db.Database.MigrateAsync();
            else
                await db.Database.EnsureCreatedAsync();
            break;
        }
        catch (Exception ex) when (attempt < maxAttempts)
        {
            var startupLogger = app.Services.GetRequiredService<ILogger<Program>>();
            var delay = TimeSpan.FromSeconds(Math.Pow(2, attempt));
            startupLogger.LogWarning(ex,
                "Database migration attempt {Attempt}/{Max} failed. Retrying in {Delay}s.",
                attempt, maxAttempts, delay.TotalSeconds);
            await Task.Delay(delay);
        }
    }
}

{
    using var scope = app.Services.CreateScope();
    var db = scope.ServiceProvider.GetRequiredService<RecipesDbContext>();
    var unitSeeder = new MeasurementUnitSeeder(db);
    await unitSeeder.SeedAsync(default);
}

if (app.Environment.IsDevelopment())
{
    app.UseSwagger();
    app.UseSwaggerUI();

    if (app.Configuration.GetValue("Seed:Enabled", false))
    {
        using var scope = app.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<RecipesDbContext>();
        if (!await db.Recipes.AnyAsync())
        {
            var passwordHasher = scope.ServiceProvider.GetRequiredService<IPasswordHasher>();
            var seeder = new DemoDataSeeder(db, passwordHasher);
            await seeder.SeedAsync(default);
        }
    }
}

app.UseCors("Frontend");

app.UseAuthentication();
app.UseAuthorization();
app.UseMiddleware<Recipes.Api.Idempotency.IdempotencyMiddleware>();

app.MapHealthChecks("/health").AllowAnonymous();

app.MapAuthEndpoints();
app.MapRecipesEndpoints();
app.MapShoppingListsEndpoints();
app.MapProductsEndpoints();
app.MapReferenceDataEndpoints();
app.MapMealPlansEndpoints();
app.MapExpensesEndpoints();
app.MapPersonsEndpoints();
app.MapHouseholdsEndpoints();
app.MapAdminEndpoints();
app.MapCookingLogEndpoints();
app.MapUserEndpoints();
app.MapUnitsEndpoints();

app.Run();

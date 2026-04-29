using NASettlementReport.Host.Web.Components;
using NASettlementReport.Host.Shared.Services;
using NASettlementReport.Host.Web.Services;
using Microsoft.FluentUI.AspNetCore.Components;
using NASettlementReport.Core.Services;

var builder = WebApplication.CreateBuilder(args);

// Add services to the container.
builder.Services.AddRazorComponents()
    .AddInteractiveServerComponents();

// Add FluentUI services
builder.Services.AddFluentUIComponents();

// Add device-specific services used by the NASettlementReport.Host.Shared project
builder.Services.AddSingleton<IFormFactor, FormFactor>();

// Add configuration persistence service
builder.Services.AddSingleton<ConfigPersistenceService>();

var app = builder.Build();

// Configure the HTTP request pipeline.
if (!app.Environment.IsDevelopment())
{
    app.UseExceptionHandler("/Error", createScopeForErrors: true);
    // The default HSTS value is 30 days. You may want to change this for production scenarios, see https://aka.ms/aspnetcore-hsts.
    app.UseHsts();
}
app.UseStatusCodePagesWithReExecute("/not-found", createScopeForStatusCodePages: true);
app.UseHttpsRedirection();

app.UseAntiforgery();

app.MapStaticAssets();

app.MapRazorComponents<App>()
    .AddInteractiveServerRenderMode()
    .AddAdditionalAssemblies(
        typeof(NASettlementReport.Host.Shared._Imports).Assembly);

app.Run();

using Microsoft.Extensions.Logging;
using NASettlementReport.Host.Shared.Services;
using NASettlementReport.Host.Services;
using Microsoft.FluentUI.AspNetCore.Components;
using NASettlementReport.Core.Services;

namespace NASettlementReport.Host;

public static class MauiProgram
{
    public static MauiApp CreateMauiApp()
    {
        var builder = MauiApp.CreateBuilder();
        builder
            .UseMauiApp<App>()
            .ConfigureFonts(fonts =>
            {
                fonts.AddFont("OpenSans-Regular.ttf", "OpenSansRegular");
            });

        // Add device-specific services used by the NASettlementReport.Host.Shared project
        builder.Services.AddSingleton<IFormFactor, FormFactor>();

        // Add Blazor WebView
        builder.Services.AddMauiBlazorWebView();

        // Add FluentUI components
        builder.Services.AddFluentUIComponents();

        // Add configuration persistence service
        builder.Services.AddSingleton<ConfigPersistenceService>();

#if DEBUG
        builder.Services.AddBlazorWebViewDeveloperTools();
        builder.Logging.AddDebug();
#endif

        return builder.Build();
    }
}

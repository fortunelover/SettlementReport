using System.IO;
using System.Text.Json;

namespace NASettlementReport.Core.Services;

/// <summary>
/// 配置持久化服务 - 保存到本地JSON文件
/// </summary>
public class ConfigPersistenceService
{
    private readonly string _configDir;
    private readonly string _dbConfigFile;
    private readonly string _siteConfigFile;
    private readonly string _calcConfigFile;

    public ConfigPersistenceService()
    {
        _configDir = Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "config");
        _dbConfigFile = Path.Combine(_configDir, "database.json");
        _siteConfigFile = Path.Combine(_configDir, "sites.json");
        _calcConfigFile = Path.Combine(_configDir, "calculation.json");

        EnsureConfigDir();
    }

    private void EnsureConfigDir()
    {
        if (!Directory.Exists(_configDir))
        {
            Directory.CreateDirectory(_configDir);
        }
    }

    // 数据库配置
    public DatabaseConfig LoadDatabaseConfig()
    {
        if (!File.Exists(_dbConfigFile))
        {
            return new DatabaseConfig();
        }

        var json = File.ReadAllText(_dbConfigFile);
        return JsonSerializer.Deserialize<DatabaseConfig>(json) ?? new DatabaseConfig();
    }

    public void SaveDatabaseConfig(DatabaseConfig config)
    {
        var json = JsonSerializer.Serialize(config, new JsonSerializerOptions
        {
            WriteIndented = true
        });
        File.WriteAllText(_dbConfigFile, json);
    }

    // 站点配置
    public List<SiteConfig> LoadSiteConfigs()
    {
        if (!File.Exists(_siteConfigFile))
        {
            return GetDefaultSiteConfigs();
        }

        var json = File.ReadAllText(_siteConfigFile);
        return JsonSerializer.Deserialize<List<SiteConfig>>(json) ?? GetDefaultSiteConfigs();
    }

    public void SaveSiteConfigs(List<SiteConfig> configs)
    {
        var json = JsonSerializer.Serialize(configs, new JsonSerializerOptions
        {
            WriteIndented = true
        });
        File.WriteAllText(_siteConfigFile, json);
    }

    // 计算参数配置
    public CalculationConfig LoadCalculationConfig()
    {
        if (!File.Exists(_calcConfigFile))
        {
            return new CalculationConfig();
        }

        var json = File.ReadAllText(_calcConfigFile);
        return JsonSerializer.Deserialize<CalculationConfig>(json) ?? new CalculationConfig();
    }

    public void SaveCalculationConfig(CalculationConfig config)
    {
        var json = JsonSerializer.Serialize(config, new JsonSerializerOptions
        {
            WriteIndented = true
        });
        File.WriteAllText(_calcConfigFile, json);
    }

    private List<SiteConfig> GetDefaultSiteConfigs()
    {
        return new List<SiteConfig>
        {
            new SiteConfig { SiteCode = "US", SiteName = "美国", OrgId = 12656901, IsActive = true },
            new SiteConfig { SiteCode = "CA", SiteName = "加拿大", OrgId = 12656901, IsActive = true },
            new SiteConfig { SiteCode = "MX", SiteName = "墨西哥", OrgId = 12656901, IsActive = true },
            new SiteConfig { SiteCode = "BR_HK", SiteName = "巴西(香港)", OrgId = 12656901, IsActive = true },
        };
    }

    public void ResetAll()
    {
        if (File.Exists(_dbConfigFile)) File.Delete(_dbConfigFile);
        if (File.Exists(_siteConfigFile)) File.Delete(_siteConfigFile);
        if (File.Exists(_calcConfigFile)) File.Delete(_calcConfigFile);
    }
}

public class DatabaseConfig
{
    public string Server { get; set; } = "";
    public int Port { get; set; } = 1433;
    public string Database { get; set; } = "";
    public string Username { get; set; } = "";
    public string Password { get; set; } = "";
    public int TimeoutSeconds { get; set; } = 30;

    public string GetConnectionString()
    {
        return $"Server={Server},{Port};Database={Database};User Id={Username};Password={Password};Timeout={TimeoutSeconds};TrustServerCertificate=True;";
    }
}

public class SiteConfig
{
    public string SiteCode { get; set; } = "";
    public string SiteName { get; set; } = "";
    public int OrgId { get; set; }
    public bool IsActive { get; set; }
}

public class CalculationConfig
{
    public int BatchSize { get; set; } = 20000;
    public int MatchMonths { get; set; } = 6;
}
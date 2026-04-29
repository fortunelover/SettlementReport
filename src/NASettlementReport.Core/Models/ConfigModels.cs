using Newtonsoft.Json;
using System.Collections.Generic;

namespace NASettlementReport.Core.Models;

/// <summary>
/// 数据库连接配置模型
/// </summary>
public class DbConnectionConfigModel
{
    public string ConfigName { get; set; }

    public string DataSource { get; set; }

    public string InitialCatalog { get; set; }

    public string UserId { get; set; }

    public string Password { get; set; }

    public bool IntegratedSecurity { get; set; }

    public int ConnectTimeout { get; set; } = 30;

    public string DbConnStr { get; set; }
}

/// <summary>
/// 应用配置模型
/// </summary>
public class AppConfigModel
{
    /// <summary>
    /// 数据库连接配置集合
    /// </summary>
    public List<DbConnectionConfigModel> DatabaseConnections { get; set; } = new();

    /// <summary>
    /// 站点配置
    /// </summary>
    public List<SiteConfigModel> Sites { get; set; } = new();

    /// <summary>
    /// 默认站点列表（北美）
    /// </summary>
    public List<string> DefaultSiteCodes { get; set; } = new() { "US", "CA", "MX", "BR_HK" };

    /// <summary>
    /// 批量处理大小
    /// </summary>
    public int BatchSize { get; set; } = 20000;

    /// <summary>
    /// 最大重试次数
    /// </summary>
    public int MaxRetryCount { get; set; } = 6;
}
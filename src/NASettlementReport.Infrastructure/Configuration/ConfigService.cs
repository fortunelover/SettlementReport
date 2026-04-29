using NASettlementReport.Core.Models;
using Newtonsoft.Json;
using System;
using System.IO;

namespace NASettlementReport.Infrastructure.Configuration;

/// <summary>
/// 配置服务
/// </summary>
public class ConfigService
{
    private static AppConfigModel _appConfig;
    private static readonly string _configFilePath = "Config/appsettings.json";

    /// <summary>
    /// 应用配置
    /// </summary>
    public static AppConfigModel AppConfig
    {
        get
        {
            if (_appConfig == null)
            {
                LoadConfig();
            }
            return _appConfig ?? new AppConfigModel();
        }
    }

    /// <summary>
    /// 加载配置
    /// </summary>
    public static void LoadConfig()
    {
        try
        {
            if (File.Exists(_configFilePath))
            {
                var json = File.ReadAllText(_configFilePath);
                _appConfig = JsonConvert.DeserializeObject<AppConfigModel>(json);
            }
            else
            {
                _appConfig = new AppConfigModel();
                SaveConfig();
            }
        }
        catch (Exception ex)
        {
            Console.WriteLine($"配置加载失败: {ex.Message}");
            _appConfig = new AppConfigModel();
        }
    }

    /// <summary>
    /// 保存配置
    /// </summary>
    public static void SaveConfig()
    {
        try
        {
            var directory = Path.GetDirectoryName(_configFilePath);
            if (!string.IsNullOrEmpty(directory) && !Directory.Exists(directory))
            {
                Directory.CreateDirectory(directory);
            }

            var json = JsonConvert.SerializeObject(_appConfig, Formatting.Indented);
            File.WriteAllText(_configFilePath, json);
        }
        catch (Exception ex)
        {
            Console.WriteLine($"配置保存失败: {ex.Message}");
        }
    }

    /// <summary>
    /// 获取数据库连接字符串
    /// </summary>
    public static string GetConnectionString(string configName)
    {
        var conn = AppConfig.DatabaseConnections?.Find(x => x.ConfigName == configName);
        return conn?.DbConnStr ?? string.Empty;
    }

    /// <summary>
    /// 获取默认站点列表
    /// </summary>
    public static string GetDefaultSiteCodes()
    {
        return string.Join(",", AppConfig.DefaultSiteCodes ?? new List<string> { "US", "CA", "MX", "BR_HK" });
    }
}
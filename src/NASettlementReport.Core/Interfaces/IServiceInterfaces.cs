using NASettlementReport.Core.Enums;
using NASettlementReport.Core.Models;
using System;
using System.Collections.Generic;
using System.Threading.Tasks;

namespace NASettlementReport.Core.Interfaces;

/// <summary>
/// 结算报告服务接口
/// </summary>
public interface ISettlementService
{
    /// <summary>
    /// 执行完整计算流程
    /// </summary>
    Task<CalculationResult> ExecuteFullCalculation(DateTime startDate, string siteCodes = null);

    /// <summary>
    /// 执行单个步骤
    /// </summary>
    Task<StepResult> ExecuteStep(CalculationStep step, DateTime startDate, string siteCodes = null);

    /// <summary>
    /// 获取结算报告列表
    /// </summary>
    List<SettlementReportModel> GetSettlementReports(DateTime startDate, string siteCode);

    /// <summary>
    /// 获取汇总报表
    /// </summary>
    List<SettlementReportSummaryModel> GetSummaryReports(DateTime startDate);
}

/// <summary>
/// 配送货件服务接口
/// </summary>
public interface IDeliveryService
{
    /// <summary>
    /// 获取配送货件列表
    /// </summary>
    List<DeliveryModel> GetDeliveries(DateTime startDate, string siteCode);

    /// <summary>
    /// 更新配送货件费率
    /// </summary>
    Task<int> UpdateDeliveryRates(DateTime startDate, string siteCodes);
}

/// <summary>
/// 计算服务接口
/// </summary>
public interface ICalculateService
{
    /// <summary>
    /// 计算费率
    /// </summary>
    Task<int> CalculateRates(DateTime startDate, string siteCodes);

    /// <summary>
    /// 回填结算时间
    /// </summary>
    Task<int> BackfillSettlementDate(DateTime startDate, int maxAttempts = 6);

    /// <summary>
    /// 回填配送时间
    /// </summary>
    Task<int> BackfillDeliveryTime(DateTime startDate, int maxAttempts = 6);

    /// <summary>
    /// 生成预估报告
    /// </summary>
    Task<int> GenerateEstimateReport(DateTime startDate, DateTime endDate, string siteCodes);

    /// <summary>
    /// 标记预估状态
    /// </summary>
    Task<int> MarkEstimatedStatus(DateTime startDate);

    /// <summary>
    /// 生成汇总报表
    /// </summary>
    Task<int> GenerateSummaryReport(DateTime startDate, string siteCodes);
}

/// <summary>
/// 计算结果
/// </summary>
public class CalculationResult
{
    public string BatchId { get; set; }
    public DateTime StartTime { get; set; }
    public DateTime? EndTime { get; set; }
    public bool Success { get; set; }
    public List<StepResult> StepResults { get; set; } = new();
    public string ErrorMessage { get; set; }
}

/// <summary>
/// 步骤结果
/// </summary>
public class StepResult
{
    public CalculationStep Step { get; set; }
    public string StepName { get; set; }
    public StepStatus Status { get; set; }
    public DateTime StartTime { get; set; }
    public DateTime? EndTime { get; set; }
    public int RowsAffected { get; set; }
    public string ErrorMessage { get; set; }
}
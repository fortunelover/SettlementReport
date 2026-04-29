using NASettlementReport.Core.Enums;
using NASettlementReport.Core.Interfaces;
using NASettlementReport.Core.Models;
using System;
using System.Collections.Generic;
using System.Threading.Tasks;

namespace NASettlementReport.Core.Services;

/// <summary>
/// 计算服务实现
/// </summary>
public class CalculateService : ICalculateService
{
    private readonly IDbService _dbService;

    public CalculateService(IDbService dbService)
    {
        _dbService = dbService;
    }

    /// <summary>
    /// 计算费率（步骤2）
    /// </summary>
    public async Task<int> CalculateRates(DateTime startDate, string siteCodes)
    {
        var sql = $@"
EXEC sp_NA_CalculateRates
    @StartDate = '{startDate:yyyy-MM-dd}',
    @SiteCodes = '{siteCodes}',
    @BatchSize = 20000";

        return await _dbService.ExecuteCommandAsync(sql);
    }

    /// <summary>
    /// 回填结算时间（步骤3）
    /// </summary>
    public async Task<int> BackfillSettlementDate(DateTime startDate, int maxAttempts = 6)
    {
        var sql = $@"
EXEC sp_NA_BackfillSettlementDate
    @BaseMonth = '{startDate:yyyy-MM-dd}',
    @MaxAttempts = {maxAttempts}";

        return await _dbService.ExecuteCommandAsync(sql);
    }

    /// <summary>
    /// 回填配送时间（步骤4）
    /// </summary>
    public async Task<int> BackfillDeliveryTime(DateTime startDate, int maxAttempts = 6)
    {
        var sql = $@"
-- Step 4: 结算报告回填配送时间
DECLARE @BaseMonth DATE = '{startDate:yyyy-MM-dd}';
DECLARE @MaxAttempts INT = {maxAttempts};
DECLARE @CurrentAttempt INT = 0;
DECLARE @TotalUpdates INT = 0;

WHILE @CurrentAttempt < @MaxAttempts
BEGIN
    DECLARE @SearchMonth DATE = DATEADD(MONTH, -@CurrentAttempt, @BaseMonth);

    UPDATE s
    SET
        DeliveryTime = d.EstimatedArrivalDate,
        ReportMonth = LEFT(CONVERT(CHAR(10), d.StartTime, 120), 7)
    FROM NA_SettlementReport s
    INNER JOIN NA_Delivery d
        ON s.SiteCode = d.SiteCode
        AND s.OrderId = d.OrderId
        AND s.Sku = d.Sku
    WHERE s.StartTime = @BaseMonth
        AND d.StartTime = @SearchMonth
        AND (s.DeliveryTime IS NULL OR s.DeliveryTime = '1900-01-01')
        AND d.StartTime IS NOT NULL;

    SET @TotalUpdates = @TotalUpdates + @@ROWCOUNT;

    IF @@ROWCOUNT = 0 AND NOT EXISTS (
        SELECT 1 FROM NA_SettlementReport
        WHERE StartTime = @BaseMonth
            AND (DeliveryTime IS NULL OR DeliveryTime = '1900-01-01')
    ) BREAK;

    SET @CurrentAttempt = @CurrentAttempt + 1;
END

SELECT @TotalUpdates;";

        var result = _dbService.GetScalar(sql);
        return Convert.ToInt32(result ?? 0);
    }

    /// <summary>
    /// 生成预估报告（步骤5）
    /// </summary>
    public async Task<int> GenerateEstimateReport(DateTime startDate, DateTime endDate, string siteCodes)
    {
        var sql = $@"
EXEC sp_NA_GenerateEstimateReport
    @StartDate = '{startDate:yyyy-MM-dd}',
    @EndDate = '{endDate:yyyy-MM-dd}',
    @SiteCodes = '{siteCodes}'";

        return await _dbService.ExecuteCommandAsync(sql);
    }

    /// <summary>
    /// 标记预估状态（步骤6）
    /// </summary>
    public async Task<int> MarkEstimatedStatus(DateTime startDate)
    {
        var sql = $@"
UPDATE T1
SET T1.IsEstimated = 1
FROM NA_SettlementReport T1
INNER JOIN NA_SettlementReport_Estimate T2
    ON T1.SiteCode = T2.SiteCode
    AND T1.OrderId = T2.OrderId
    AND T1.Sku = T2.Sku
WHERE T1.StartTime = '{startDate:yyyy-MM-dd}'
    AND T2.StartTime < '{startDate:yyyy-MM-dd}'";

        return await _dbService.ExecuteCommandAsync(sql);
    }

    /// <summary>
    /// 生成汇总报表（步骤7）
    /// </summary>
    public async Task<int> GenerateSummaryReport(DateTime startDate, string siteCodes)
    {
        var sql = $@"
EXEC sp_NA_GenerateSummaryReport
    @StartDate = '{startDate:yyyy-MM-dd}',
    @SiteCodes = '{siteCodes}'";

        return await _dbService.ExecuteCommandAsync(sql);
    }
}

/// <summary>
/// 结算报告服务实现
/// </summary>
public class SettlementService : ISettlementService
{
    private readonly IDbService _dbService;
    private readonly ICalculateService _calculateService;

    public SettlementService(IDbService dbService, ICalculateService calculateService)
    {
        _dbService = dbService;
        _calculateService = calculateService;
    }

    /// <summary>
    /// 执行完整计算流程
    /// </summary>
    public async Task<CalculationResult> ExecuteFullCalculation(DateTime startDate, string siteCodes = null)
    {
        var result = new CalculationResult
        {
            BatchId = Guid.NewGuid().ToString(),
            StartTime = DateTime.Now,
            Success = true
        };

        siteCodes = siteCodes ?? "US,CA,MX,BR_HK";

        var steps = new[]
        {
            CalculationStep.Step1_Preprocessing,
            CalculationStep.Step2_RateCalculation,
            CalculationStep.Step3_DeliveryBackfill,
            CalculationStep.Step4_SettlementBackfill,
            CalculationStep.Step5_GenerateEstimate,
            CalculationStep.Step6_MarkEstimated,
            CalculationStep.Step7_GenerateSummary
        };

        foreach (var step in steps)
        {
            var stepResult = await ExecuteStep(step, startDate, siteCodes);
            result.StepResults.Add(stepResult);

            if (stepResult.Status == StepStatus.Failed)
            {
                result.Success = false;
                result.ErrorMessage = $"Step {step} failed: {stepResult.ErrorMessage}";
                break;
            }
        }

        result.EndTime = DateTime.Now;
        return result;
    }

    /// <summary>
    /// 执行单个步骤
    /// </summary>
    public async Task<StepResult> ExecuteStep(CalculationStep step, DateTime startDate, string siteCodes = null)
    {
        var result = new StepResult
        {
            Step = step,
            StepName = GetStepName(step),
            StartTime = DateTime.Now,
            Status = StepStatus.Running
        };

        siteCodes = siteCodes ?? "US,CA,MX,BR_HK";

        try
        {
            int rowsAffected = 0;

            switch (step)
            {
                case CalculationStep.Step1_Preprocessing:
                    // 数据预处理（类目映射等）- 可通过配置或SQL执行
                    rowsAffected = await PreprocessData(startDate, siteCodes);
                    break;

                case CalculationStep.Step2_RateCalculation:
                    rowsAffected = await _calculateService.CalculateRates(startDate, siteCodes);
                    break;

                case CalculationStep.Step3_DeliveryBackfill:
                    rowsAffected = await _calculateService.BackfillSettlementDate(startDate);
                    break;

                case CalculationStep.Step4_SettlementBackfill:
                    rowsAffected = await _calculateService.BackfillDeliveryTime(startDate);
                    break;

                case CalculationStep.Step5_GenerateEstimate:
                    var endDate = new DateTime(startDate.Year, startDate.Month, 1).AddMonths(1);
                    rowsAffected = await _calculateService.GenerateEstimateReport(startDate, endDate, siteCodes);
                    break;

                case CalculationStep.Step6_MarkEstimated:
                    rowsAffected = await _calculateService.MarkEstimatedStatus(startDate);
                    break;

                case CalculationStep.Step7_GenerateSummary:
                    rowsAffected = await _calculateService.GenerateSummaryReport(startDate, siteCodes);
                    break;
            }

            result.RowsAffected = rowsAffected;
            result.Status = StepStatus.Success;
        }
        catch (Exception ex)
        {
            result.Status = StepStatus.Failed;
            result.ErrorMessage = ex.Message;
        }

        result.EndTime = DateTime.Now;
        return result;
    }

    /// <summary>
    /// 数据预处理
    /// </summary>
    private async Task<int> PreprocessData(DateTime startDate, string siteCodes)
    {
        // 更新类目字段
        var sql = $@"
UPDATE TOP(20000) t
SET t.Category = m.CategoryName
FROM NA_SettlementReport t
INNER JOIN NA_CategoryMapping m ON t.Sku = m.Sku AND t.SiteCode = m.SiteCode
WHERE t.StartTime = '{startDate:yyyy-MM-dd}'
    AND t.SiteCode IN (SELECT value FROM STRING_SPLIT('{siteCodes}', ','))
    AND (t.Category IS NULL OR t.Category = '')";

        return await _dbService.ExecuteCommandAsync(sql);
    }

    /// <summary>
    /// 获取步骤名称
    /// </summary>
    private string GetStepName(CalculationStep step)
    {
        return step switch
        {
            CalculationStep.Step1_Preprocessing => "数据预处理",
            CalculationStep.Step2_RateCalculation => "费率计算",
            CalculationStep.Step3_DeliveryBackfill => "配送回填结算时间",
            CalculationStep.Step4_SettlementBackfill => "结算回填配送时间",
            CalculationStep.Step5_GenerateEstimate => "生成预估报告",
            CalculationStep.Step6_MarkEstimated => "标记预估状态",
            CalculationStep.Step7_GenerateSummary => "生成汇总报表",
            _ => "未知步骤"
        };
    }

    /// <summary>
    /// 获取结算报告列表
    /// </summary>
    public List<SettlementReportModel> GetSettlementReports(DateTime startDate, string siteCode)
    {
        return _dbService.QueryList<SettlementReportModel>(
            "StartTime = @startTime AND SiteCode = @siteCode",
            new { startTime = startDate, siteCode = siteCode });
    }

    /// <summary>
    /// 获取汇总报表
    /// </summary>
    public List<SettlementReportSummaryModel> GetSummaryReports(DateTime startDate)
    {
        return _dbService.QueryList<SettlementReportSummaryModel>(
            "StartTime = @startTime",
            new { startTime = startDate });
    }
}

/// <summary>
/// 配送货件服务实现
/// </summary>
public class DeliveryService : IDeliveryService
{
    private readonly IDbService _dbService;

    public DeliveryService(IDbService dbService)
    {
        _dbService = dbService;
    }

    /// <summary>
    /// 获取配送货件列表
    /// </summary>
    public List<DeliveryModel> GetDeliveries(DateTime startDate, string siteCode)
    {
        return _dbService.QueryList<DeliveryModel>(
            "StartTime = @startTime AND SiteCode = @siteCode",
            new { startTime = startDate, siteCode = siteCode });
    }

    /// <summary>
    /// 更新配送货件费率
    /// </summary>
    public async Task<int> UpdateDeliveryRates(DateTime startDate, string siteCodes)
    {
        var month = startDate.ToString("yyyy-MM");
        var sql = $@"
EXEC sp_NA_UpdateDeliveryRates
    @Month = '{month}',
    @SiteCodes = '{siteCodes}'";

        return await _dbService.ExecuteCommandAsync(sql);
    }
}
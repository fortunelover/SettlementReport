namespace NASettlementReport.Core.Enums;

/// <summary>
/// 数据来源类型
/// </summary>
public enum DataSourceType
{
    /// <summary>
    /// 实际结算数据
    /// </summary>
    Actual,

    /// <summary>
    /// 预估数据
    /// </summary>
    Estimate
}

/// <summary>
/// 计算步骤
/// </summary>
public enum CalculationStep
{
    /// <summary>
    /// 步骤1: 数据预处理
    /// </summary>
    Step1_Preprocessing = 1,

    /// <summary>
    /// 步骤2: 费率计算
    /// </summary>
    Step2_RateCalculation = 2,

    /// <summary>
    /// 步骤3: 配送回填结算时间
    /// </summary>
    Step3_DeliveryBackfill = 3,

    /// <summary>
    /// 步骤4: 结算回填配送时间
    /// </summary>
    Step4_SettlementBackfill = 4,

    /// <summary>
    /// 步骤5: 生成预估报告
    /// </summary>
    Step5_GenerateEstimate = 5,

    /// <summary>
    /// 步骤6: 标记预估状态
    /// </summary>
    Step6_MarkEstimated = 6,

    /// <summary>
    /// 步骤7: 生成汇总报表
    /// </summary>
    Step7_GenerateSummary = 7
}

/// <summary>
/// 计算步骤状态
/// </summary>
public enum StepStatus
{
    /// <summary>
    /// 待执行
    /// </summary>
    Pending,

    /// <summary>
    /// 执行中
    /// </summary>
    Running,

    /// <summary>
    /// 成功完成
    /// </summary>
    Success,

    /// <summary>
    /// 失败
    /// </summary>
    Failed
}

/// <summary>
/// 区域类型
/// </summary>
public enum RegionType
{
    /// <summary>
    /// 北美
    /// </summary>
    NorthAmerica,

    /// <summary>
    /// 欧洲
    /// </summary>
    Europe,

    /// <summary>
    /// 亚洲
    /// </summary>
    Asia
}
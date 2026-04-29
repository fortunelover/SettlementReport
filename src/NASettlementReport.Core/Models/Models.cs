using SqlSugar;
using System;

namespace NASettlementReport.Core.Models;

/// <summary>
/// 站点配置模型
/// </summary>
[SugarTable("NA_SiteConfig")]
public class SiteConfigModel
{
    [SugarColumn(IsPrimaryKey = true, Length = 10)]
    public string SiteCode { get; set; }

    [SugarColumn(Length = 50)]
    public string SiteName { get; set; }

    public int OrgId { get; set; }

    [SugarColumn(Length = 20)]
    public string Region { get; set; }

    public bool IsActive { get; set; } = true;

    public DateTime? CreateTime { get; set; }

    public DateTime? UpdateTime { get; set; }
}

/// <summary>
/// 结算报告模型
/// </summary>
[SugarTable("NA_SettlementReport")]
public class SettlementReportModel
{
    [SugarColumn(IsPrimaryKey = true, IsIdentity = true)]
    public long Id { get; set; }

    [SugarColumn(Length = 10)]
    public string SiteCode { get; set; }

    [SugarColumn(Length = 50)]
    public string OrderId { get; set; }

    [SugarColumn(Length = 50)]
    public string Sku { get; set; }

    [SugarColumn(Length = 20)]
    public string OrderType { get; set; }

    public int Qty { get; set; }

    // 金额字段
    public decimal ProductSales { get; set; }
    public decimal ShippingCredits { get; set; }
    public decimal GiftWrapCredits { get; set; }
    public decimal Promotional { get; set; }
    public decimal SalesTax { get; set; }
    public decimal MarketplaceTax { get; set; }
    public decimal SellingFee { get; set; }
    public decimal FbaFee { get; set; }
    public decimal IntegralCost { get; set; }
    public decimal OtherTransactionFee { get; set; }
    public decimal OtherFee { get; set; }
    public decimal Total { get; set; }
    public decimal ReferTotal { get; set; }

    // 类目和费率
    [SugarColumn(Length = 100, IsNullable = true)]
    public string Category { get; set; }

    [SugarColumn(IsNullable = true, DecimalDigits = 6)]
    public decimal? CommissionRate { get; set; }

    [SugarColumn(IsNullable = true, DecimalDigits = 6)]
    public decimal? DeliveryRate { get; set; }

    // 时间字段
    public DateTime StartTime { get; set; }
    public DateTime EndTime { get; set; }

    [SugarColumn(IsNullable = true)]
    public DateTime? DeliveryTime { get; set; }

    [SugarColumn(IsNullable = true)]
    public DateTime? SettlementDate { get; set; }

    [SugarColumn(Length = 20, IsNullable = true)]
    public string ReportMonth { get; set; }

    // 状态字段
    public bool IsEstimated { get; set; }

    [SugarColumn(Length = 20)]
    public string DataSource { get; set; } = "实际";

    [SugarColumn(Length = 20, IsNullable = true)]
    public string TypeDesc { get; set; }

    // 系统字段
    [SugarColumn(Length = 20)]
    public string Platform { get; set; } = "Amazon";

    [SugarColumn(Length = 200, IsNullable = true)]
    public string Comment { get; set; }

    public DateTime? CreateTime { get; set; }

    public DateTime? UpdateTime { get; set; }
}

/// <summary>
/// 配送货件模型
/// </summary>
[SugarTable("NA_Delivery")]
public class DeliveryModel
{
    [SugarColumn(IsPrimaryKey = true, IsIdentity = true)]
    public long Id { get; set; }

    [SugarColumn(Length = 10)]
    public string SiteCode { get; set; }

    [SugarColumn(Length = 50)]
    public string OrderId { get; set; }

    [SugarColumn(Length = 50)]
    public string Sku { get; set; }

    public int Qty { get; set; }

    // 价格字段
    public decimal ItemPrice { get; set; }
    public decimal ShippingPrice { get; set; }
    public decimal GiftWrapPrice { get; set; }
    public decimal ItemPromoDiscount { get; set; }
    public decimal ShipmentPromoDiscount { get; set; }
    public decimal SalesTax { get; set; }
    public decimal MarketplaceTax { get; set; }

    // 计算字段
    [SugarColumn(IsNullable = true, DecimalDigits = 6)]
    public decimal? CommissionRate { get; set; }

    [SugarColumn(IsNullable = true, DecimalDigits = 6)]
    public decimal? DeliveryRate { get; set; }

    [SugarColumn(IsNullable = true, DecimalDigits = 6)]
    public decimal? CommissionFee { get; set; }

    [SugarColumn(IsNullable = true, DecimalDigits = 6)]
    public decimal? DeliveryFee { get; set; }

    public decimal PointsGranted { get; set; }

    // 类目和时间
    [SugarColumn(Length = 100, IsNullable = true)]
    public string Category { get; set; }

    public DateTime StartTime { get; set; }
    public DateTime EstimatedArrivalDate { get; set; }

    [SugarColumn(IsNullable = true)]
    public DateTime? SettlementDate { get; set; }

    // 系统字段
    [SugarColumn(Length = 20)]
    public string Platform { get; set; } = "Amazon";

    public DateTime? CreateTime { get; set; }

    public DateTime? UpdateTime { get; set; }
}

/// <summary>
/// 预估结算报告模型
/// </summary>
[SugarTable("NA_SettlementReport_Estimate")]
public class SettlementReportEstimateModel
{
    [SugarColumn(IsPrimaryKey = true, IsIdentity = true)]
    public long Id { get; set; }

    public DateTime Date { get; set; }

    [SugarColumn(Length = 20)]
    public string Type { get; set; }

    [SugarColumn(Length = 10)]
    public string SiteCode { get; set; }

    [SugarColumn(Length = 50)]
    public string OrderId { get; set; }

    [SugarColumn(Length = 50)]
    public string Sku { get; set; }

    public int Qty { get; set; }

    public decimal ProductSales { get; set; }
    public decimal ShippingPrice { get; set; }
    public decimal GiftWrapPrice { get; set; }
    public decimal Promotional { get; set; }
    public decimal SalesTax { get; set; }
    public decimal MarketplaceTax { get; set; }
    public decimal CommissionFee { get; set; }
    public decimal DeliveryFee { get; set; }
    public decimal PointsGranted { get; set; }
    public decimal OtherTransactionFee { get; set; }
    public decimal OtherFee { get; set; }
    public decimal Total { get; set; }
    public decimal ReferTotal { get; set; }

    [SugarColumn(Length = 20)]
    public string Platform { get; set; } = "Amazon";

    [SugarColumn(Length = 200, IsNullable = true)]
    public string Comment { get; set; }

    public DateTime StartTime { get; set; }
    public DateTime EndTime { get; set; }

    [SugarColumn(Length = 20)]
    public string SourceType { get; set; } = "预估";

    public DateTime? CreateTime { get; set; }
}

/// <summary>
/// 汇总报表模型
/// </summary>
[SugarTable("NA_SettlementReport_Summary")]
public class SettlementReportSummaryModel
{
    [SugarColumn(IsPrimaryKey = true, IsIdentity = true)]
    public long Id { get; set; }

    [SugarColumn(Length = 50, IsNullable = true)]
    public string BillNo { get; set; }

    [SugarColumn(Length = 10, IsNullable = true)]
    public string DocumentStatus { get; set; } = "C";

    public DateTime Date { get; set; }

    [SugarColumn(Length = 20)]
    public string Type { get; set; }

    [SugarColumn(Length = 10)]
    public string SiteCode { get; set; }

    [SugarColumn(Length = 50)]
    public string OrderId { get; set; }

    [SugarColumn(Length = 50)]
    public string Sku { get; set; }

    public int Qty { get; set; }

    public decimal ProductSales { get; set; }
    public decimal ShippingPrice { get; set; }
    public decimal GiftWrapPrice { get; set; }
    public decimal Promotional { get; set; }
    public decimal SalesTax { get; set; }
    public decimal MarketplaceTax { get; set; }
    public decimal CommissionFee { get; set; }
    public decimal DeliveryFee { get; set; }
    public decimal PointsGranted { get; set; }
    public decimal OtherTransactionFee { get; set; }
    public decimal OtherFee { get; set; }
    public decimal Total { get; set; }
    public decimal ReferTotal { get; set; }

    [SugarColumn(Length = 20)]
    public string Platform { get; set; } = "Amazon";

    [SugarColumn(Length = 200, IsNullable = true)]
    public string Comment { get; set; }

    public DateTime StartTime { get; set; }
    public DateTime EndTime { get; set; }

    [SugarColumn(Length = 20)]
    public string DataSource { get; set; }

    [SugarColumn(Length = 50, IsNullable = true)]
    public string DataSourceComment { get; set; }

    public DateTime? CreateTime { get; set; }
}

/// <summary>
/// 计算日志模型
/// </summary>
[SugarTable("NA_CalculationLog")]
public class CalculationLogModel
{
    [SugarColumn(IsPrimaryKey = true, IsIdentity = true)]
    public long Id { get; set; }

    [SugarColumn(Length = 50)]
    public string BatchId { get; set; }

    public int StepNo { get; set; }

    [SugarColumn(Length = 100)]
    public string StepName { get; set; }

    public DateTime StartTime { get; set; }

    [SugarColumn(IsNullable = true)]
    public DateTime? EndTime { get; set; }

    [SugarColumn(Length = 20)]
    public string Status { get; set; }

    public int RowsAffected { get; set; }

    [SugarColumn(Length = 500, IsNullable = true)]
    public string ErrorMessage { get; set; }

    public DateTime? CreateTime { get; set; }
}
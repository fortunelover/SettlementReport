-- =============================================
-- 北美结算报告数据库结构
-- 创建日期: 2026-04-29
-- =============================================

-- 站点配置表
IF OBJECT_ID('NA_SiteConfig', 'U') IS NOT NULL DROP TABLE NA_SiteConfig;
CREATE TABLE NA_SiteConfig (
    SiteCode NVARCHAR(10) PRIMARY KEY,
    SiteName NVARCHAR(50) NOT NULL,
    OrgId INT NOT NULL,
    Region NVARCHAR(20) NOT NULL,  -- 北美/欧洲/亚洲
    IsActive BIT DEFAULT 1,
    CreateTime DATETIME DEFAULT GETDATE(),
    UpdateTime DATETIME NULL
);

-- 初始化站点数据
INSERT INTO NA_SiteConfig (SiteCode, SiteName, OrgId, Region) VALUES
('US', '美国', 12656901, '北美'),
('CA', '加拿大', 12656901, '北美'),
('MX', '墨西哥', 12656901, '北美'),
('BR_HK', '巴西香港', 12656901, '北美');

-- =============================================
-- 结算报告表
-- =============================================
IF OBJECT_ID('NA_SettlementReport', 'U') IS NOT NULL DROP TABLE NA_SettlementReport;
CREATE TABLE NA_SettlementReport (
    Id BIGINT PRIMARY KEY IDENTITY(1,1),
    SiteCode NVARCHAR(10) NOT NULL,
    OrderId NVARCHAR(50) NOT NULL,
    Sku NVARCHAR(50) NOT NULL,
    OrderType NVARCHAR(20) NOT NULL,  -- Order/Pedido/Refund等
    Qty INT NOT NULL DEFAULT 0,

    -- 金额字段
    ProductSales DECIMAL(18,6) DEFAULT 0,
    ShippingCredits DECIMAL(18,6) DEFAULT 0,
    GiftWrapCredits DECIMAL(18,6) DEFAULT 0,
    Promotional DECIMAL(18,6) DEFAULT 0,
    SalesTax DECIMAL(18,6) DEFAULT 0,
    MarketplaceTax DECIMAL(18,6) DEFAULT 0,
    SellingFee DECIMAL(18,6) DEFAULT 0,      -- 佣金费
    FbaFee DECIMAL(18,6) DEFAULT 0,           -- 配送费
    IntegralCost DECIMAL(18,6) DEFAULT 0,     -- 积分成本
    OtherTransactionFee DECIMAL(18,6) DEFAULT 0,
    OtherFee DECIMAL(18,6) DEFAULT 0,
    Total DECIMAL(18,6) DEFAULT 0,
    ReferTotal DECIMAL(18,6) DEFAULT 0,

    -- 类目和费率
    Category NVARCHAR(100) NULL,              -- 三级类目
    CommissionRate DECIMAL(18,6) NULL,        -- 佣金率
    DeliveryRate DECIMAL(18,6) NULL,          -- 配送费率

    -- 时间字段
    StartTime DATE NOT NULL,                  -- 报告开始时间
    EndTime DATE NOT NULL,                    -- 报告结束时间
    DeliveryTime DATE NULL,                   -- 预估送达时间
    SettlementDate DATE NULL,                 -- 结算时间
    ReportMonth NVARCHAR(20) NULL,            -- 报表月份

    -- 状态字段
    IsEstimated BIT DEFAULT 0,                -- 是否已预估
    DataSource NVARCHAR(20) DEFAULT '实际',   -- 数据来源: 实际/预估
    TypeDesc NVARCHAR(20) NULL,               -- 类型描述

    -- 系统字段
    Platform NVARCHAR(20) DEFAULT 'Amazon',
    Comment NVARCHAR(200) NULL,
    CreateTime DATETIME DEFAULT GETDATE(),
    UpdateTime DATETIME NULL,

    -- 索引
    INDEX IX_Settlement_SiteOrderSku (SiteCode, OrderId, Sku),
    INDEX IX_Settlement_StartTime (StartTime),
    INDEX IX_Settlement_Category (Category)
);

-- =============================================
-- 配送货件表
-- =============================================
IF OBJECT_ID('NA_Delivery', 'U') IS NOT NULL DROP TABLE NA_Delivery;
CREATE TABLE NA_Delivery (
    Id BIGINT PRIMARY KEY IDENTITY(1,1),
    SiteCode NVARCHAR(10) NOT NULL,
    OrderId NVARCHAR(50) NOT NULL,
    Sku NVARCHAR(50) NOT NULL,
    Qty INT NOT NULL DEFAULT 0,

    -- 价格字段
    ItemPrice DECIMAL(18,6) DEFAULT 0,
    ShippingPrice DECIMAL(18,6) DEFAULT 0,
    GiftWrapPrice DECIMAL(18,6) DEFAULT 0,
    ItemPromoDiscount DECIMAL(18,6) DEFAULT 0,
    ShipmentPromoDiscount DECIMAL(18,6) DEFAULT 0,
    SalesTax DECIMAL(18,6) DEFAULT 0,
    MarketplaceTax DECIMAL(18,6) DEFAULT 0,

    -- 计算字段
    CommissionRate DECIMAL(18,6) NULL,        -- 佣金率
    DeliveryRate DECIMAL(18,6) NULL,          -- 配送费率
    CommissionFee DECIMAL(18,6) NULL,         -- 佣金费
    DeliveryFee DECIMAL(18,6) NULL,           -- 配送费
    PointsGranted DECIMAL(18,6) DEFAULT 0,    -- 积分赠送

    -- 类目和时间
    Category NVARCHAR(100) NULL,
    StartTime DATE NOT NULL,                  -- 开始时间
    EstimatedArrivalDate DATE NOT NULL,       -- 预估送达日期
    SettlementDate DATE NULL,                 -- 结算日期

    -- 系统字段
    Platform NVARCHAR(20) DEFAULT 'Amazon',
    CreateTime DATETIME DEFAULT GETDATE(),
    UpdateTime DATETIME NULL,

    -- 索引
    INDEX IX_Delivery_SiteOrderSku (SiteCode, OrderId, Sku),
    INDEX IX_Delivery_ArrivalDate (EstimatedArrivalDate),
    INDEX IX_Delivery_StartTime (StartTime)
);

-- =============================================
-- 预估结算报告表
-- =============================================
IF OBJECT_ID('NA_SettlementReport_Estimate', 'U') IS NOT NULL DROP TABLE NA_SettlementReport_Estimate;
CREATE TABLE NA_SettlementReport_Estimate (
    Id BIGINT PRIMARY KEY IDENTITY(1,1),

    -- 同 NA_SettlementReport 结构
    Date DATE NOT NULL,
    Type NVARCHAR(20) NOT NULL,
    SiteCode NVARCHAR(10) NOT NULL,
    OrderId NVARCHAR(50) NOT NULL,
    Sku NVARCHAR(50) NOT NULL,
    Qty INT NOT NULL DEFAULT 0,

    ProductSales DECIMAL(18,6) DEFAULT 0,
    ShippingPrice DECIMAL(18,6) DEFAULT 0,
    GiftWrapPrice DECIMAL(18,6) DEFAULT 0,
    Promotional DECIMAL(18,6) DEFAULT 0,
    SalesTax DECIMAL(18,6) DEFAULT 0,
    MarketplaceTax DECIMAL(18,6) DEFAULT 0,
    CommissionFee DECIMAL(18,6) DEFAULT 0,
    DeliveryFee DECIMAL(18,6) DEFAULT 0,
    PointsGranted DECIMAL(18,6) DEFAULT 0,
    OtherTransactionFee DECIMAL(18,6) DEFAULT 0,
    OtherFee DECIMAL(18,6) DEFAULT 0,
    Total DECIMAL(18,6) DEFAULT 0,
    ReferTotal DECIMAL(18,6) DEFAULT 0,

    Platform NVARCHAR(20) DEFAULT 'Amazon',
    Comment NVARCHAR(200) NULL,
    StartTime DATE NOT NULL,
    EndTime DATE NOT NULL,

    SourceType NVARCHAR(20) DEFAULT '预估',
    CreateTime DATETIME DEFAULT GETDATE(),

    INDEX IX_Estimate_SiteOrderSku (SiteCode, OrderId, Sku),
    INDEX IX_Estimate_StartTime (StartTime)
);

-- =============================================
-- 最终汇总报表
-- =============================================
IF OBJECT_ID('NA_SettlementReport_Summary', 'U') IS NOT NULL DROP TABLE NA_SettlementReport_Summary;
CREATE TABLE NA_SettlementReport_Summary (
    Id BIGINT PRIMARY KEY IDENTITY(1,1),

    -- 单据信息
    BillNo NVARCHAR(50) NULL,
    DocumentStatus NVARCHAR(10) DEFAULT 'C',  -- C=创建, A=审核

    -- 同 NA_SettlementReport 结构
    Date DATE NOT NULL,
    Type NVARCHAR(20) NOT NULL,
    SiteCode NVARCHAR(10) NOT NULL,
    OrderId NVARCHAR(50) NOT NULL,
    Sku NVARCHAR(50) NOT NULL,
    Qty INT NOT NULL DEFAULT 0,

    ProductSales DECIMAL(18,2) DEFAULT 0,
    ShippingPrice DECIMAL(18,2) DEFAULT 0,
    GiftWrapPrice DECIMAL(18,2) DEFAULT 0,
    Promotional DECIMAL(18,2) DEFAULT 0,
    SalesTax DECIMAL(18,2) DEFAULT 0,
    MarketplaceTax DECIMAL(18,2) DEFAULT 0,
    CommissionFee DECIMAL(18,2) DEFAULT 0,
    DeliveryFee DECIMAL(18,2) DEFAULT 0,
    PointsGranted DECIMAL(18,2) DEFAULT 0,
    OtherTransactionFee DECIMAL(18,2) DEFAULT 0,
    OtherFee DECIMAL(18,2) DEFAULT 0,
    Total DECIMAL(18,2) DEFAULT 0,
    ReferTotal DECIMAL(18,2) DEFAULT 0,

    Platform NVARCHAR(20) DEFAULT 'Amazon',
    Comment NVARCHAR(200) NULL,
    StartTime DATE NOT NULL,
    EndTime DATE NOT NULL,

    -- 数据来源标识
    DataSource NVARCHAR(20) NOT NULL,         -- 实际/预估
    DataSourceComment NVARCHAR(50) NULL,      -- 来源描述

    CreateTime DATETIME DEFAULT GETDATE(),

    INDEX IX_Summary_SiteOrderSku (SiteCode, OrderId, Sku),
    INDEX IX_Summary_StartTime (StartTime),
    INDEX IX_Summary_DataSource (DataSource)
);

-- =============================================
-- 类目映射表（SKU到类目的映射）
-- =============================================
IF OBJECT_ID('NA_CategoryMapping', 'U') IS NOT NULL DROP TABLE NA_CategoryMapping;
CREATE TABLE NA_CategoryMapping (
    Id INT PRIMARY KEY IDENTITY(1,1),
    Sku NVARCHAR(50) NOT NULL,
    CategoryName NVARCHAR(100) NOT NULL,
    OrgId INT NOT NULL,
    SiteCode NVARCHAR(10) NOT NULL,
    IsActive BIT DEFAULT 1,
    CreateTime DATETIME DEFAULT GETDATE(),

    INDEX IX_CategoryMapping_SkuSite (Sku, SiteCode)
);

-- =============================================
-- 计算日志表
-- =============================================
IF OBJECT_ID('NA_CalculationLog', 'U') IS NOT NULL DROP TABLE NA_CalculationLog;
CREATE TABLE NA_CalculationLog (
    Id BIGINT PRIMARY KEY IDENTITY(1,1),
    BatchId NVARCHAR(50) NOT NULL,            -- 批次ID
    StepNo INT NOT NULL,                      -- 步骤编号
    StepName NVARCHAR(100) NOT NULL,          -- 步骤名称
    StartTime DATETIME NOT NULL,
    EndTime DATETIME NULL,
    Status NVARCHAR(20) NOT NULL,             -- Running/Success/Failed
    RowsAffected INT DEFAULT 0,
    ErrorMessage NVARCHAR(500) NULL,
    CreateTime DATETIME DEFAULT GETDATE(),

    INDEX IX_Log_BatchId (BatchId),
    INDEX IX_Log_StartTime (StartTime)
);
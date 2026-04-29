-- =============================================
-- 费率计算存储过程
-- 步骤2: 计算佣金率和配送费率
-- =============================================

CREATE OR ALTER PROCEDURE sp_NA_CalculateRates
    @StartDate DATE,
    @SiteCodes NVARCHAR(200) = 'US,CA,MX,BR_HK',  -- 逗号分隔的站点列表
    @BatchSize INT = 20000
AS
BEGIN
    SET NOCOUNT ON;

    -- Step 1: 创建临时表存储费率计算结果
    IF OBJECT_ID('tempdb..#CategoryRates') IS NOT NULL DROP TABLE #CategoryRates;

    SELECT
        SiteCode,
        Category,
        SUM(CASE WHEN ProductSales > 0 THEN SellingFee ELSE 0 END) AS GroupTotalSellingFee,
        SUM(CASE WHEN ProductSales > 0 THEN ProductSales ELSE 0 END) AS GroupTotalProductSales,
        SUM(CASE WHEN ProductSales > 0 THEN FbaFee ELSE 0 END) AS GroupTotalFbaFee,
        COUNT(*) AS RecordCount
    INTO #CategoryRates
    FROM NA_SettlementReport WITH(NOLOCK)
    WHERE StartTime = @StartDate
        AND OrderType IN ('Order', 'Pedido')
        AND ProductSales > 0
        AND SiteCode IN (SELECT value FROM STRING_SPLIT(@SiteCodes, ','))
    GROUP BY SiteCode, Category;

    CREATE CLUSTERED INDEX IX_CategoryRates ON #CategoryRates (SiteCode, Category);

    -- Step 2: 批量更新费率
    DECLARE @CurrentBatch INT = 0;
    DECLARE @TotalRows INT = 0;

    WHILE 1=1
    BEGIN
        UPDATE TOP(@BatchSize) T
        SET
            CommissionRate = CASE
                WHEN R.GroupTotalProductSales > 0
                THEN ROUND(R.GroupTotalSellingFee / R.GroupTotalProductSales, 4)
                ELSE NULL
            END,
            DeliveryRate = CASE
                WHEN R.GroupTotalProductSales > 0
                THEN ROUND(R.GroupTotalFbaFee / R.GroupTotalProductSales, 4)
                ELSE NULL
            END,
            UpdateTime = GETDATE()
        FROM NA_SettlementReport T
        INNER JOIN #CategoryRates R
            ON T.SiteCode = R.SiteCode AND T.Category = R.Category
        WHERE T.StartTime = @StartDate
            AND T.OrderType IN ('Order', 'Pedido')
            AND T.ProductSales > 0
            AND T.SiteCode IN (SELECT value FROM STRING_SPLIT(@SiteCodes, ','))
            AND (T.CommissionRate IS NULL OR T.DeliveryRate IS NULL);

        IF @@ROWCOUNT < @BatchSize BREAK;
        SET @CurrentBatch = @CurrentBatch + 1;
        SET @TotalRows = @TotalRows + @@ROWCOUNT;

        PRINT FORMAT(GETDATE(), 'yyyy-MM-dd HH:mm:ss') + ' - Batch ' + CAST(@CurrentBatch AS VARCHAR) + ' completed';
        WAITFOR DELAY '00:00:01';
    END

    PRINT 'Total rows updated: ' + CAST(@TotalRows AS VARCHAR);

    DROP TABLE #CategoryRates;
END


-- =============================================
-- 配送货件费率更新存储过程
-- 步骤2补充: 更新配送货件表的费率和费用
-- =============================================

CREATE OR ALTER PROCEDURE sp_NA_UpdateDeliveryRates
    @Month NVARCHAR(20),  -- 格式: '2026-04'
    @SiteCodes NVARCHAR(200) = 'US,CA,MX,BR_HK'
AS
BEGIN
    SET NOCOUNT ON;

    -- Step 1: 从结算报告获取有效费率
    IF OBJECT_ID('tempdb..#ValidSettlement') IS NOT NULL DROP TABLE #ValidSettlement;

    SELECT
        SiteCode,
        Category,
        FORMAT(StartTime, 'yyyy-MM') AS YearMonth,
        AVG(CommissionRate) AS CommissionRate,
        AVG(DeliveryRate) AS DeliveryRate,
        COUNT(*) AS RecordCount
    INTO #ValidSettlement
    FROM NA_SettlementReport
    WHERE FORMAT(StartTime, 'yyyy-MM') = @Month
        AND CommissionRate IS NOT NULL
        AND DeliveryRate IS NOT NULL
        AND SiteCode IN (SELECT value FROM STRING_SPLIT(@SiteCodes, ','))
    GROUP BY SiteCode, Category, FORMAT(StartTime, 'yyyy-MM');

    CREATE NONCLUSTERED INDEX IX_ValidSettlement ON #ValidSettlement (SiteCode, Category, YearMonth);

    -- Step 2: 更新配送货件表
    UPDATE d
    SET
        CommissionRate = s.CommissionRate,
        DeliveryRate = s.DeliveryRate,
        CommissionFee = ISNULL(d.ItemPrice, 0) * s.CommissionRate,
        DeliveryFee = ISNULL(d.ItemPrice, 0) * s.DeliveryRate,
        UpdateTime = GETDATE()
    FROM NA_Delivery d
    INNER JOIN #ValidSettlement s
        ON d.SiteCode = s.SiteCode
        AND d.Category = s.Category
        AND FORMAT(d.EstimatedArrivalDate, 'yyyy-MM') = s.YearMonth
    WHERE FORMAT(d.EstimatedArrivalDate, 'yyyy-MM') = @Month
        AND ISNULL(d.ItemPrice, 0) <> 0
        AND d.SiteCode IN (SELECT value FROM STRING_SPLIT(@SiteCodes, ','))
        AND (d.CommissionRate IS NULL OR d.CommissionRate = 0
            OR d.DeliveryRate IS NULL OR d.DeliveryRate = 0);

    PRINT 'Updated delivery records: ' + CAST(@@ROWCOUNT AS VARCHAR);

    DROP TABLE #ValidSettlement;
END


-- =============================================
-- 时间回填存储过程
-- 步骤3: 配送货件回填结算时间
-- =============================================

CREATE OR ALTER PROCEDURE sp_NA_BackfillSettlementDate
    @BaseMonth DATE,
    @MaxAttempts INT = 6
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @CurrentAttempt INT = 0;
    DECLARE @LastUpdateCount INT;
    DECLARE @TotalUpdates INT = 0;

    WHILE @CurrentAttempt < @MaxAttempts
    BEGIN
        DECLARE @SearchMonth DATE = DATEADD(MONTH, -@CurrentAttempt, @BaseMonth);

        UPDATE d
        SET SettlementDate = s.StartTime,
            UpdateTime = GETDATE()
        FROM NA_Delivery d
        INNER JOIN NA_SettlementReport s
            ON s.SiteCode = d.SiteCode
            AND s.OrderId = d.OrderId
            AND s.Sku = d.Sku
        WHERE d.StartTime = @BaseMonth
            AND s.StartTime = @SearchMonth
            AND s.TypeDesc = '订单'
            AND s.StartTime IS NOT NULL
            AND (d.SettlementDate IS NULL OR d.SettlementDate = '1900-01-01');

        SET @LastUpdateCount = @@ROWCOUNT;
        SET @TotalUpdates = @TotalUpdates + @LastUpdateCount;

        PRINT 'Attempt ' + CAST((@CurrentAttempt + 1) AS VARCHAR) +
              ': Search month ' + FORMAT(@SearchMonth, 'yyyy-MM-dd') +
              ', updated ' + CAST(@LastUpdateCount AS VARCHAR) + ' rows';

        IF @LastUpdateCount = 0
        BEGIN
            IF NOT EXISTS (
                SELECT 1 FROM NA_Delivery
                WHERE StartTime = @BaseMonth
                    AND (SettlementDate IS NULL OR SettlementDate = '1900-01-01')
            )
            BEGIN
                PRINT 'All records matched, done.';
                BREAK;
            END
        END

        SET @CurrentAttempt = @CurrentAttempt + 1;
    END

    PRINT 'Total updated: ' + CAST(@TotalUpdates AS VARCHAR);
END


-- =============================================
-- 生成预估结算报告存储过程
-- 步骤5: 从配送货件生成预估数据
-- =============================================

CREATE OR ALTER PROCEDURE sp_NA_GenerateEstimateReport
    @StartDate DATE,
    @EndDate DATE,
    @SiteCodes NVARCHAR(200) = 'US,CA,MX,BR_HK'
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO NA_SettlementReport_Estimate
    (
        Date, Type, SiteCode, OrderId, Sku, Qty,
        ProductSales, ShippingPrice, GiftWrapPrice,
        Promotional, SalesTax, MarketplaceTax,
        CommissionFee, DeliveryFee, PointsGranted,
        OtherTransactionFee, OtherFee,
        Total, ReferTotal,
        Platform, Comment, StartTime, EndTime
    )
    SELECT
        d.EstimatedArrivalDate AS Date,
        '预估' AS Type,
        d.SiteCode,
        d.OrderId,
        d.Sku,
        d.Qty,
        ISNULL(d.ItemPrice, 0) AS ProductSales,
        ISNULL(d.ShippingPrice, 0) AS ShippingPrice,
        ISNULL(d.GiftWrapPrice, 0) AS GiftWrapPrice,
        ISNULL(d.ItemPromoDiscount, 0) + ISNULL(d.ShipmentPromoDiscount, 0) AS Promotional,
        ISNULL(d.SalesTax, 0) AS SalesTax,
        ISNULL(d.MarketplaceTax, 0) AS MarketplaceTax,
        ISNULL(d.CommissionFee, 0) AS CommissionFee,
        ISNULL(d.DeliveryFee, 0) AS DeliveryFee,
        ISNULL(d.PointsGranted, 0) AS PointsGranted,
        0 AS OtherTransactionFee,
        0 AS OtherFee,
        (ISNULL(d.ItemPrice, 0) + ISNULL(d.ShippingPrice, 0) +
         ISNULL(d.ItemPromoDiscount, 0) + ISNULL(d.ShipmentPromoDiscount, 0) +
         ISNULL(d.SalesTax, 0) + ISNULL(d.MarketplaceTax, 0) +
         ISNULL(d.CommissionFee, 0) + ISNULL(d.DeliveryFee, 0) +
         ISNULL(d.PointsGranted, 0) + ISNULL(d.GiftWrapPrice, 0)) AS Total,
        (ISNULL(d.ItemPrice, 0) + ISNULL(d.ShippingPrice, 0) +
         ISNULL(d.ItemPromoDiscount, 0) + ISNULL(d.ShipmentPromoDiscount, 0) +
         ISNULL(d.SalesTax, 0) + ISNULL(d.MarketplaceTax, 0) +
         ISNULL(d.CommissionFee, 0) + ISNULL(d.DeliveryFee, 0) +
         ISNULL(d.PointsGranted, 0) + ISNULL(d.GiftWrapPrice, 0)) AS ReferTotal,
        'Amazon' AS Platform,
        '' AS Comment,
        DATEFROMPARTS(YEAR(d.EstimatedArrivalDate), MONTH(d.EstimatedArrivalDate), 1) AS StartTime,
        EOMONTH(d.EstimatedArrivalDate) AS EndTime
    FROM NA_Delivery d WITH(NOLOCK)
    WHERE d.SiteCode IN (SELECT value FROM STRING_SPLIT(@SiteCodes, ','))
        AND (d.SettlementDate IS NULL OR d.SettlementDate = '1900-01-01' OR d.SettlementDate >= @EndDate)
        AND d.EstimatedArrivalDate >= @StartDate AND d.EstimatedArrivalDate < @EndDate
        AND d.StartTime = @StartDate;

    PRINT 'Generated estimate records: ' + CAST(@@ROWCOUNT AS VARCHAR);
END


-- =============================================
-- 生成最终汇总报表存储过程
-- 步骤7: 合并实际和预估数据
-- =============================================

CREATE OR ALTER PROCEDURE sp_NA_GenerateSummaryReport
    @StartDate DATE,
    @SiteCodes NVARCHAR(200) = 'US,CA,MX,BR_HK'
AS
BEGIN
    SET NOCOUNT ON;

    -- 清空当月汇总表
    DELETE FROM NA_SettlementReport_Summary WHERE StartTime = @StartDate;

    -- 插入实际结算数据
    INSERT INTO NA_SettlementReport_Summary
    (
        BillNo, DocumentStatus, Date, Type, SiteCode, OrderId, Sku, Qty,
        ProductSales, ShippingPrice, GiftWrapPrice, Promotional,
        SalesTax, MarketplaceTax, CommissionFee, DeliveryFee,
        PointsGranted, OtherTransactionFee, OtherFee,
        Total, ReferTotal,
        Platform, Comment, StartTime, EndTime, DataSource, DataSourceComment
    )
    SELECT
        '' AS BillNo,
        'C' AS DocumentStatus,
        StartTime AS Date,
        OrderType AS Type,
        SiteCode,
        OrderId,
        Sku,
        Qty,
        ProductSales,
        ShippingCredits AS ShippingPrice,
        GiftWrapCredits AS GiftWrapPrice,
        Promotional,
        SalesTax,
        MarketplaceTax,
        SellingFee AS CommissionFee,
        FbaFee AS DeliveryFee,
        IntegralCost AS PointsGranted,
        OtherTransactionFee,
        OtherFee,
        Total,
        ReferTotal,
        Platform,
        Comment,
        StartTime,
        EndTime,
        '实际' AS DataSource,
        TypeDesc AS DataSourceComment
    FROM NA_SettlementReport
    WHERE StartTime = @StartDate
        AND SiteCode IN (SELECT value FROM STRING_SPLIT(@SiteCodes, ','))
        AND TypeDesc = '订单';

    PRINT 'Inserted actual records: ' + CAST(@@ROWCOUNT AS VARCHAR);

    -- 插入预估数据
    INSERT INTO NA_SettlementReport_Summary
    (
        BillNo, DocumentStatus, Date, Type, SiteCode, OrderId, Sku, Qty,
        ProductSales, ShippingPrice, GiftWrapPrice, Promotional,
        SalesTax, MarketplaceTax, CommissionFee, DeliveryFee,
        PointsGranted, OtherTransactionFee, OtherFee,
        Total, ReferTotal,
        Platform, Comment, StartTime, EndTime, DataSource, DataSourceComment
    )
    SELECT
        '' AS BillNo,
        'C' AS DocumentStatus,
        Date,
        Type,
        SiteCode,
        OrderId,
        Sku,
        Qty,
        ProductSales,
        ShippingPrice,
        GiftWrapPrice,
        Promotional,
        SalesTax,
        MarketplaceTax,
        CommissionFee,
        DeliveryFee,
        PointsGranted,
        OtherTransactionFee,
        OtherFee,
        Total,
        ReferTotal,
        Platform,
        Comment,
        StartTime,
        EndTime,
        '预估' AS DataSource,
        '预估' AS DataSourceComment
    FROM NA_SettlementReport_Estimate
    WHERE StartTime = @StartDate;

    PRINT 'Inserted estimate records: ' + CAST(@@ROWCOUNT AS VARCHAR);
END
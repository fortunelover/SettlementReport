--基础数据处理（结算报告表处理异常SKU）
/**更新异常SKU**/
-- 精确匹配：OldSku = FSKU
UPDATE T1 
SET T1.FSKU = T2.MapSku
FROM T_UG_SETTLEMENTREPORT_NEW AS T1 
INNER JOIN T_AMA_ProductMap AS T2 
    ON T1.FSKU = T2.OldSku
WHERE 1=1   AND  T1.FSITE IN ('AU','KSA','UAE','IN','SGD','JP')
    AND NOT EXISTS (
        SELECT 1 
        FROM T_BD_MATERIAL AS T3 
        WHERE T3.FNUMBER = T1.FSKU
    );

-- 仅处理第一步未更新的记录
UPDATE T1 
SET T1.FSKU = T2.MapSku
FROM T_UG_SETTLEMENTREPORT_NEW AS T1 
INNER JOIN T_AMA_ProductMap AS T2 
    ON CHARINDEX(T1.FSKU, T2.OldSku) > 0  -- 等价于 T2.OldSku LIKE '%' + T1.FSKU + '%'
WHERE  1=1 AND  T1.FSITE IN ('AU','KSA','UAE','IN','SGD','JP')
    AND NOT EXISTS (SELECT 1 FROM T_BD_MATERIAL WHERE FNUMBER = T1.FSKU)
    -- 关键：排除已经通过精确匹配更新过的（或原本就存在的）
    AND NOT EXISTS (SELECT 1 FROM T_AMA_ProductMap WHERE OldSku = T1.FSKU);
	

--去除后缀
update T_UG_SETTLEMENTREPORT_NEW set  FSKU=REPLACE(FSKU,'JP','') WHERE  FSITE='JP'  AND FSTARTTIME>='2026-04-01'  
and FSKU LIKE '%JP%';
update T_UG_SETTLEMENTREPORT_NEW set  FSKU=REPLACE(FSKU,'X','') WHERE  FSITE='JP'  AND FSTARTTIME>='2026-04-01'  
and FSKU LIKE '%X%' and  FSKU not like '%PX%' and  FSKU not like '%USX%' AND  FSKU not like '%45297X%'
	

--基础数据处理（配送货件表处理异常SKU）
/**更新异常SKU**/
-- ==================================================================
-- 步骤 1: 精确匹配更新（高性能）
-- ==================================================================
UPDATE T1 
SET T1.FSKU = T2.MapSku
FROM [T_UG_Delivery] AS T1 
INNER JOIN T_AMA_ProductMap AS T2 
    ON T1.FSKU = T2.OldSku  -- 精确匹配
WHERE 1=1   AND  T1.FSITE IN ('AU','KSA','UAE','IN','SGD','JP')
	AND NOT EXISTS (
		SELECT 1 
		FROM T_BD_MATERIAL AS T3 
		WHERE T3.FNUMBER = T1.FSKU
	);

-- ==================================================================
-- 步骤 2: 模糊匹配兜底（仅处理未被步骤1更新的记录）
-- ==================================================================
UPDATE T1 
SET T1.FSKU = T2.MapSku
FROM [T_UG_Delivery] AS T1 
INNER JOIN T_AMA_ProductMap AS T2 
    ON T2.OldSku LIKE '%' + T1.FSKU + '%'  -- 模糊包含
WHERE  1=1   AND  T1.FSITE IN ('AU','KSA','UAE','IN','SGD','JP')
    -- 仍需满足：原始 SKU 不在物料表中
    AND NOT EXISTS (
        SELECT 1 
        FROM T_BD_MATERIAL AS T3 
        WHERE T3.FNUMBER = T1.FSKU
    )
    -- 关键：排除已经通过“精确匹配”能匹配到的 OldSku（避免重复/冲突）
    AND NOT EXISTS (
        SELECT 1 
        FROM T_AMA_ProductMap AS T4 
        WHERE T4.OldSku = T1.FSKU
    );

--去除后缀
update [T_UG_Delivery] set  FSKU=REPLACE(FSKU,'JP','') WHERE  FSITE='JP'  AND FSTARTTIME>='2026-04-01'  
and FSKU LIKE '%JP%';
update [T_UG_Delivery] set  FSKU=REPLACE(FSKU,'X','') WHERE  FSITE='JP'  AND FSTARTTIME>='2026-04-01'  
and FSKU LIKE '%X%' and  FSKU not like '%PX%' and  FSKU not like '%USX%' AND  FSKU not like '%45297X%'



--------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
BEGIN /**其他1.窗口①结算报告（三级品类+佣金率+配送费率）*/


DECLARE @Fdate  DATE = '2026-04-01';

-- Step 0: 创建站点列表临时表
IF OBJECT_ID('tempdb..#Sites') IS NOT NULL DROP TABLE #Sites;
CREATE TABLE #Sites (SiteCode NVARCHAR(10));
INSERT INTO #Sites VALUES 
--('CA'),('US'),('MX'),('BR_HK');/*北美*/
--('DE'),('FR'),('UK'),('IT'),('ES'),('NL'),('BE'),('SE'),('TR'),('PL'),('IE');/*欧洲*/
('JP'),('AU'),('KSA'),('UAE'),('IN'),('SGD');/*日本+其他*/

-- Step 1: 预计算站点-组织ID映射
IF OBJECT_ID('tempdb..#SiteOrgMap') IS NOT NULL DROP TABLE #SiteOrgMap;
CREATE TABLE #SiteOrgMap (SiteCode NVARCHAR(10), OrgId INT);
INSERT INTO #SiteOrgMap VALUES 
('US', 12656901),('CA', 12656901),('MX', 12656901),('BR_HK', 12656901),/*北美*/
('JP', 161517008),('KSA', 7225346), ('UAE', 7225346),('AU', 7225346),('IN', 7225346),('SGD', 7225346), /*日本+其他*/
('DE', 7225346),('UK', 7225346),('FR', 7225346),('ES', 7225346),('IT', 7225346),('NL', 7225346), /*欧洲*/
('BE', 7225346),('SE', 7225346),('TR', 7225346),('PL', 7225346),('IE', 7225346);  /*欧洲*/
-- 根据实际业务调整

-- Step 1.1: 预先缓存类目映射表（关键优化）
IF OBJECT_ID('tempdb..#CategoryMapping') IS NOT NULL DROP TABLE #CategoryMapping;
SELECT 
    m.FNUMBER AS SKU,
    l.FNAME AS CategoryName,
    m.FUSEORGID,
    som.SiteCode
INTO #CategoryMapping
FROM T_BD_MATERIAL m
INNER JOIN T_UG_SKUGROUP g ON m.FTHIRDSKUGROUP = g.FID  
INNER JOIN T_UG_SKUGROUP_L l ON l.FID = g.FID
INNER JOIN #SiteOrgMap som ON m.FUSEORGID = som.OrgId
WHERE g.F_LEVEL = '三级类目';

CREATE CLUSTERED INDEX IX_CategoryMapping ON #CategoryMapping (SKU, SiteCode);

-- Step 1.2: 批量更新三级类目（大幅优化）
DECLARE @BatchSize INT = 20000;  -- 增大批次
DECLARE @CurrentBatch INT = 0;

WHILE 1=1
BEGIN
    UPDATE TOP(@BatchSize) t1
    SET t1.FTHIRDCATEGORY = cm.CategoryName
    FROM T_UG_SETTLEMENTREPORT_NEW t1
    INNER JOIN #CategoryMapping cm ON t1.FSKU = cm.SKU AND t1.FSITE = cm.SiteCode
    WHERE t1.FSTARTTIME=@Fdate
      AND t1.FSITE IN (SELECT SiteCode FROM #Sites)
      AND (t1.FTHIRDCATEGORY IS NULL OR t1.FTHIRDCATEGORY = '');

    IF @@ROWCOUNT < @BatchSize BREAK;
    SET @CurrentBatch = @CurrentBatch + 1;
    PRINT FORMAT(GETDATE(), 'yyyy-MM-dd HH:mm:ss') + ' - Step 2 Batch ' + CAST(@CurrentBatch AS VARCHAR) + ' completed, rows affected: ' + CAST(@@ROWCOUNT AS VARCHAR);
    CHECKPOINT;  -- 强制写入日志
    WAITFOR DELAY '00:00:01';
END


-- Step 2: 创建汇总临时表
IF OBJECT_ID('tempdb..#CategoryRates') IS NOT NULL DROP TABLE #CategoryRates;

SELECT 
    FSITE,
    FTHIRDCATEGORY,
    SUM(CASE WHEN ProductSales > 0 THEN SellingFee ELSE 0 END) AS GroupTotalSellingFee,
    SUM(CASE WHEN ProductSales > 0 THEN ProductSales ELSE 0 END) AS GroupTotalProductSales,
    SUM(CASE WHEN ProductSales > 0 THEN FbaFee ELSE 0 END) AS GroupTotalFbaFee
INTO #CategoryRates
FROM (
    SELECT 
        FSITE,
        FTHIRDCATEGORY,
        TRY_CAST(REPLACE(FPRODUCTSALES, NCHAR(0x2212), '-') AS DECIMAL(18,6)) AS ProductSales,
        TRY_CAST(REPLACE(FSELLINGFEE, NCHAR(0x2212), '-') AS DECIMAL(18,6)) AS SellingFee,
        TRY_CAST(REPLACE(FFBAFEE, NCHAR(0x2212), '-') AS DECIMAL(18,6)) AS FbaFee
    FROM T_UG_SETTLEMENTREPORT_NEW WITH(NOLOCK)
    WHERE FSTARTTIME=@Fdate  and  FSITE IN ('AU','KSA','UAE','IN','SGD','JP') 
        AND FTYPE IN ('Order','注文')
        AND FSITE IN (SELECT SiteCode FROM #Sites)
        AND TRY_CAST(FPRODUCTSALES AS DECIMAL(18,6)) > 0  -- 预先过滤
) t
GROUP BY FSITE, FTHIRDCATEGORY;

CREATE CLUSTERED INDEX IX_temp ON #CategoryRates (FSITE, FTHIRDCATEGORY);


-- Step 3: 批量更新费率（优化）
DECLARE @BatchSize_Rate INT = 20000;  -- 增大批次
DECLARE @CurrentBatch_Rate INT = 0;

WHILE 1=1
BEGIN
    UPDATE TOP(@BatchSize_Rate) T
    SET 
        FTHIRDCATEGORYYJRATE = CASE 
            WHEN R.GroupTotalProductSales > 0 
            THEN CAST(ROUND(R.GroupTotalSellingFee / R.GroupTotalProductSales, 4) AS NVARCHAR(20))
            ELSE NULL 
        END,
        FTHIRDCATEGORYPSFRATE = CASE 
            WHEN R.GroupTotalProductSales > 0 
            THEN CAST(ROUND(R.GroupTotalFbaFee / R.GroupTotalProductSales, 4) AS NVARCHAR(20))
            ELSE NULL 
        END
    FROM T_UG_SETTLEMENTREPORT_NEW T
    INNER JOIN #CategoryRates R 
        ON T.FSITE = R.FSITE AND T.FTHIRDCATEGORY = R.FTHIRDCATEGORY
    WHERE T.FSTARTTIME=@Fdate and  T.FSITE IN ('AU','KSA','UAE','IN','SGD','JP') 
        AND T.FSITE IN (SELECT SiteCode FROM #Sites)
        AND T.FTYPE IN ('Order','注文')
        AND TRY_CAST(T.FPRODUCTSALES AS DECIMAL(18,6)) > 0
        AND (ISNULL(T.FTHIRDCATEGORYYJRATE, '') = '' OR ISNULL(T.FTHIRDCATEGORYPSFRATE, '') = '');

    IF @@ROWCOUNT < @BatchSize_Rate BREAK;
    SET @CurrentBatch_Rate = @CurrentBatch_Rate + 1;
    PRINT FORMAT(GETDATE(), 'yyyy-MM-dd HH:mm:ss') + ' - Step 3 Batch ' + CAST(@CurrentBatch_Rate AS VARCHAR) + ' completed, rows affected: ' + CAST(@@ROWCOUNT AS VARCHAR);
    CHECKPOINT;  -- 强制写入日志
    WAITFOR DELAY '00:00:01';
END

-- 清理临时表
DROP TABLE #Sites, #CategoryRates, #SiteOrgMap, #CategoryMapping;


END
---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------

BEGIN /**其他2.窗口②配送货件（佣金率、配送费率、佣金、配送费）**/


DECLARE @FDate NVARCHAR(50) = '2026-04';    -- 基准结算月份

-- ========== 步骤 1：更新 T_UG_DELIVERY 的三级品类 ==========
UPDATE d
SET FThirdCategory = m.FNAME
FROM T_UG_DELIVERY d
INNER JOIN (
    SELECT 
        mat.FNUMBER,
        lang.FNAME,
        mat.FUSEORGID
    FROM dbo.T_BD_MATERIAL mat
    INNER JOIN dbo.T_UG_SKUGROUP grp ON mat.FTHIRDSKUGROUP = grp.FID  
    INNER JOIN dbo.T_UG_SKUGROUP_L lang ON lang.FID = grp.FID
    WHERE grp.F_LEVEL = '三级类目'
) m ON d.FSKU = m.FNUMBER
WHERE 
    ISNULL(d.FThirdCategory, '') = ''
    AND (
        (d.FSITE = 'JP' AND m.FUSEORGID = 161517008)
        OR (d.FSITE IN ('US','CA','MX') AND m.FUSEORGID = 12656901)
        OR (d.FSITE NOT IN ('JP','US','CA','MX') AND m.FUSEORGID = 7225346)
    );

-- ========== 步骤 2：从结算报告回填配送表（基于FSITE+FThirdCategory+FSTARTTIME（月份））==========
-- 创建临时有效结算数据集 - 按FSITE+FThirdCategory+FSTARTTIME（月份）分组聚合
IF OBJECT_ID('tempdb..#ValidSettlement') IS NOT NULL DROP TABLE #ValidSettlement;

-- 对相同(FSITE, FThirdCategory, FSTARTTIME)的记录进行聚合
SELECT 
    FSITE,
    FThirdCategory,
   	FORMAT(FSTARTTIME, 'yyyy-MM') AS YearMonth,
    -- 对佣金率和配送率取平均值（或可根据业务需求选择其他聚合方式）
    AVG(TRY_CAST(FTHIRDCATEGORYYJRATE AS DECIMAL(18,6))) AS CommissionRate,
    AVG(TRY_CAST(FTHIRDCATEGORYPSFRATE AS DECIMAL(18,6))) AS DeliveryRate,
    -- 统计该组合的记录数，用于调试
    COUNT(*) AS RecordCount
INTO #ValidSettlement
FROM T_UG_SETTLEMENTREPORT_NEW
WHERE  FORMAT(FSTARTTIME, 'yyyy-MM')  = @FDate   and FSITE in ('AU','KSA','UAE','IN','SGD','JP')  
    AND TRY_CAST(FTHIRDCATEGORYYJRATE AS DECIMAL(18,6)) IS NOT NULL
    AND TRY_CAST(FTHIRDCATEGORYPSFRATE AS DECIMAL(18,6)) IS NOT NULL
    AND FTHIRDCATEGORYYJRATE <> ''
    AND FTHIRDCATEGORYPSFRATE <> ''
GROUP BY FSITE, FThirdCategory,  FORMAT(FSTARTTIME, 'yyyy-MM');

-- 创建索引加速 JOIN
CREATE NONCLUSTERED INDEX IX_Settle ON #ValidSettlement (FSITE, FThirdCategory, YearMonth);

-- ========== 步骤 3：更新 T_UG_DELIVERY 的三级品类佣金率+配送费率+佣金+配送费 ==========
UPDATE d
SET 
    FCommissionRate = s.CommissionRate,
    FDeliveryRate   = s.DeliveryRate,
    FCommissionFee  = ISNULL(TRY_CAST(d.FItemPrice AS DECIMAL(18,6)), 0) * s.CommissionRate,
    FDeliveryFee    = ISNULL(TRY_CAST(d.FItemPrice AS DECIMAL(18,6)), 0) * s.DeliveryRate
FROM T_UG_DELIVERY d
INNER JOIN #ValidSettlement s 
    ON d.FSITE = s.FSITE 
    AND d.FThirdCategory = s.FThirdCategory 
    AND FORMAT(d.FEstimatedArrivalDate, 'yyyy-MM') = s.YearMonth 
WHERE FORMAT(d.FEstimatedArrivalDate, 'yyyy-MM') = @FDate and d.FSITE in ('AU','KSA','UAE','IN','SGD','JP')  
    AND ISNULL(TRY_CAST(d.FItemPrice AS DECIMAL(18,6)), 0) <> 0
    AND (
         d.FCommissionRate IS NULL   or  d.FCommissionRate =0
        OR d.FDeliveryRate IS NULL   or  d.FDeliveryRate =0
        OR d.FCommissionFee IS NULL  or  d.FCommissionFee =0
        OR d.FDeliveryFee IS NULL    or  d.FDeliveryFee =0
    );

-- 清理临时表
DROP TABLE #ValidSettlement;

END

---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
BEGIN /**其他3.窗口②配送货件（结算报告年月）**/

-- 简化版阶梯式更新
DECLARE @BaseMonth DATE = '2026-04-01';
DECLARE @MaxAttempts INT = 6;
DECLARE @CurrentAttempt INT = 0;
DECLARE @LastUpdateCount INT;

WHILE @CurrentAttempt < @MaxAttempts
BEGIN
    DECLARE @SearchSettlementMonth DATE = DATEADD(MONTH, -@CurrentAttempt, @BaseMonth);
    
    UPDATE d
    SET FSettlementDate = s.FSTARTTIME 
    FROM T_UG_DELIVERY d
    INNER JOIN T_UG_SETTLEMENTREPORT_NEW s 
        ON s.FSITE = d.FSITE 
        AND s.FORDERID = d.FORDERID 
        AND s.FSKU = d.FSKU 
    WHERE d.FSTARTTIME = @BaseMonth
        AND s.FSTARTTIME = @SearchSettlementMonth
		AND s.FTYPEDESC='正数' and  d.FSITE in ('AU','KSA','UAE','IN','SGD','JP')  
        AND s.FSTARTTIME IS NOT NULL
        AND ISNULL(d.FSITE, '') != ''
        AND ISNULL(d.FORDERID, '') != ''
        AND ISNULL(d.FSKU, '') != ''
        AND (d.FSettlementDate IS NULL OR d.FSettlementDate = '1900-01-01');
    
    SET @LastUpdateCount = @@ROWCOUNT;
    PRINT '第 ' + CAST((@CurrentAttempt + 1) AS VARCHAR(2)) + 
          ' 次尝试（结算报告 ' + FORMAT(@SearchSettlementMonth, 'yyyy-MM-dd') + 
          '），更新 ' + CAST(@LastUpdateCount AS VARCHAR(10)) + ' 行';
    
    IF @LastUpdateCount = 0
    BEGIN
        IF NOT EXISTS (
            SELECT 1 FROM T_UG_DELIVERY 
            WHERE FSTARTTIME = @BaseMonth
                AND ISNULL(FSITE, '') != ''
                AND ISNULL(FORDERID, '') != ''
                AND ISNULL(FSKU, '') != ''
                AND (FSettlementDate IS NULL OR FSettlementDate = '1900-01-01')
        )
        BEGIN
            PRINT '所有记录都已完成更新';
            BREAK;
        END
    END
    
    SET @CurrentAttempt = @CurrentAttempt + 1;
END


END 
---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------

BEGIN /**其他4.窗口①结算报告（配送货件报告月份+预计送达时间）**/

-- 可配置的阶梯式更新版本
DECLARE @BaseMonth DATE = '2026-04-01';    -- 基准结算月份
DECLARE @MaxAttempts INT = 6;               -- 最大尝试次数
DECLARE @CurrentAttempt INT = 0;
DECLARE @LastUpdateCount INT;

WHILE @CurrentAttempt < @MaxAttempts
BEGIN
    DECLARE @SearchDeliveryMonth DATE = DATEADD(MONTH, -@CurrentAttempt, @BaseMonth);
    
    UPDATE s
    SET 
		s.FDELIVERYTIME = d.FEstimatedArrivalDate,
        s.FREPORTMONTH = LEFT(CONVERT(CHAR(10), d.FSTARTTIME, 120), 7)
    FROM T_UG_SETTLEMENTREPORT_NEW s
    INNER JOIN T_UG_DELIVERY d 
        ON s.FSITE = d.FSITE 
        AND s.FORDERID = d.FORDERID 
        AND s.FSKU = d.FSKU 
    WHERE  s.FSITE in  ('AU','KSA','UAE','IN','SGD','JP')  
	    AND s.FSTARTTIME = @BaseMonth  
        AND d.FSTARTTIME = @SearchDeliveryMonth
        AND (s.FDELIVERYTIME IS NULL OR s.FDELIVERYTIME = '1900-01-01')
        AND d.FSTARTTIME IS NOT NULL;
    
    SET @LastUpdateCount = @@ROWCOUNT;
    PRINT '第 ' + CAST((@CurrentAttempt + 1) AS VARCHAR(2)) + 
          ' 次尝试（配送表 ' + FORMAT(@SearchDeliveryMonth, 'yyyy-MM-dd') + 
          '），更新 ' + CAST(@LastUpdateCount AS VARCHAR(10)) + ' 行';
    
    -- 如果没有更新记录且没有剩余未更新记录，则退出
    IF @LastUpdateCount = 0
    BEGIN
        IF NOT EXISTS (
            SELECT 1 FROM T_UG_SETTLEMENTREPORT_NEW 
            WHERE FSTARTTIME = @BaseMonth 
                AND (FDELIVERYTIME IS NULL OR FDELIVERYTIME = '1900-01-01')
        )
        BEGIN
            PRINT '所有记录都已完成更新';
            BREAK;
        END
    END
    
    SET @CurrentAttempt = @CurrentAttempt + 1;
END

END


---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------

BEGIN /**其他5.窗口③结算报告_预估**/

insert into [dbo].T_UG_SETTLEMENTREPORT_YG
(  FDate
  ,FType
  ,FSite               
  ,FOrderId            
  ,FSku                
  ,FQty                
  ,FProductSales       
  ,FShippingPrice      
  ,FGiftWrapPrice      
  ,FPromotional        
  ,FSalesTax           
  ,FMarketPlacetTax    
  ,FCommissionFee      
  ,FDeliveryFee        
  ,FPointsGranted      
  ,FOtherTransactionFee
  ,FOtherFee			
  ,FTotal				
  ,FReferTotal			
  ,FPlatform			
  ,FComment			
  ,FStartTime          
  ,FEndTime ) 
--筛选出结算报告年月字段为空且预计送达日期在本月内的明细
select --T1.FID,
T1.FEstimatedArrivalDate as FDate,/*日期**/
'正数' as FType, /*类型**/
T1.FSite as  FSite, /*站点**/
T1.FOrderId as FOrderId, /*订单单号**/
T1.FSku as FSku, /*SKU**/
T1.FQty as FQty, /*数量**/
ISNULL(t1.FItemPrice, 0) as FProductSales, /*销售金额**/
ISNULL(t1.FShippingPrice, 0)  as FShippingPrice, /*运费**/
ISNULL(T1.FGiftWrapPrice, 0)  as FGiftWrapPrice, /*包装费=礼品包装价格**/
ISNULL(T1.FItemPromoDiscount, 0)+ISNULL(T1.FShipmentPromoDiscount,0) as FPromotional, /*折扣额**/
ISNULL(T1.FSalesTax, 0) as FSalesTax, /*代收消费税**/
ISNULL(T1.FMarketPlacetTax, 0) as FMarketPlacetTax, /*代缴消费税**/
ISNULL(T1.FCommissionFee, 0) as FCommissionFee, /*佣金**/
ISNULL(T1.FDeliveryFee, 0) as FDeliveryFee, /*配送费**/
ISNULL(T1.FPointsGranted, 0) as FPointsGranted, /*积分费用**/
0 as FOtherTransactionFee, /*其他交易费**/
0 as FOtherFee, /*其他费用**/
(ISNULL(t1.FItemPrice, 0) 
+ ISNULL(t1.FShippingPrice, 0) 
+ ISNULL(T1.FItemPromoDiscount, 0) 
+ ISNULL(T1.FShipmentPromoDiscount, 0) 
+ ISNULL(T1.FSalesTax, 0) 
+ ISNULL(T1.FMarketPlacetTax, 0) 
+ ISNULL(T1.FCommissionFee, 0) 
+ ISNULL(T1.FDeliveryFee, 0) 
+ ISNULL(T1.FPointsGranted, 0)
+ ISNULL(T1.FGiftWrapPrice, 0) ) as FTotal, /*结算金额**/
(ISNULL(t1.FItemPrice, 0) 
+ ISNULL(t1.FShippingPrice, 0) 
+ ISNULL(T1.FItemPromoDiscount, 0) 
+ ISNULL(T1.FShipmentPromoDiscount, 0) 
+ ISNULL(T1.FSalesTax, 0) 
+ ISNULL(T1.FMarketPlacetTax, 0) 
+ ISNULL(T1.FCommissionFee, 0) 
+ ISNULL(T1.FDeliveryFee, 0) 
+ ISNULL(T1.FPointsGranted, 0)
+ ISNULL(T1.FGiftWrapPrice, 0)) as FReferTotal, /*参考结算金额**/
'Amazon' as FPlatform, /*平台*/
''as FComment, /*备注**/
DATEFROMPARTS(YEAR(t1.FEstimatedArrivalDate), MONTH(t1.FEstimatedArrivalDate), 1) as [FSTARTTIME], /*开始时间**/
EOMONTH(t1.FEstimatedArrivalDate) as [FENDTIME] /*结束时间**/
from T_UG_DELIVERY t1 with(nolock) 
where   FSite in ('AU','KSA','UAE','IN','SGD') and 
(FSettlementDate is null or FSettlementDate='1900-01-01'  or  FSettlementDate>='2026-05-01')
and  FEstimatedArrivalDate >= '2026-04-01' AND FEstimatedArrivalDate < '2026-05-01' and  FSTARTTIME='2026-04-01'
union all 
select --T1.FID,
T1.FEstimatedArrivalDate as FDate,/*日期**/
'正数' as FType, /*类型**/
T1.FSite as  FSite, /*站点**/
T1.FOrderId as FOrderId, /*订单单号**/
T1.FSku as FSku, /*SKU**/
T1.FQty as FQty, /*数量**/
ISNULL(t1.FItemPrice, 0) -ISNULL(t1.FItemTax, 0)  as FProductSales, /*销售金额=销售金额-商品税费*/
ISNULL(T1.FShippingPrice,0)-ISNULL(T1.FShippingTax,0) as FShippingPrice, /*运费=运费-运费税**/
ISNULL(T1.FGiftWrapPrice,0)-ISNULL(T1.FGiftWrapTax,0)  as FGiftWrapPrice, /*包装费=礼品包装价格-礼品包装税费**/
ISNULL(T1.FItemPromoDiscount,0)+ISNULL(T1.FShipmentPromoDiscount,0) as FPromotional, /*折扣额**/
ISNULL(T1.FSalesTax,0) as FSalesTax, /*代收消费税**/
ISNULL(T1.FMarketPlacetTax,0) as FMarketPlacetTax, /*代缴消费税**/
ISNULL(T1.FCommissionFee,0) as FCommissionFee, /*佣金**/
ISNULL(T1.FDeliveryFee,0) as FDeliveryFee, /*配送费**/
CAST(
        (MAX(T1.FPointsGranted) OVER (
            PARTITION BY 
                YEAR(T1.FEstimatedArrivalDate), 
                MONTH(T1.FEstimatedArrivalDate), 
                T1.FOrderId
        ) * 1.0 
         / NULLIF(SUM(T1.FQty) OVER (
             PARTITION BY 
                 YEAR(T1.FEstimatedArrivalDate), 
                 MONTH(T1.FEstimatedArrivalDate), 
                 T1.FOrderId
         ), 0)) 
        * T1.FQty 
        AS DECIMAL(18, 6)
    ) * -1 AS FPointsGranted, /*积分费用=订单单个SKU销售金额/（订单总的销售金额）*积分费用*-1**/
0 as FOtherTransactionFee, /*其他交易费**/
0 as FOtherFee, /*其他费用**/
(ISNULL(t1.FItemPrice, 0) -ISNULL(t1.FItemTax, 0)
+ ISNULL(t1.FShippingPrice, 0) -ISNULL(T1.FShippingTax,0)
+ ISNULL(T1.FItemPromoDiscount, 0) 
+ ISNULL(T1.FShipmentPromoDiscount, 0) 
+ ISNULL(T1.FSalesTax, 0) 
+ ISNULL(T1.FMarketPlacetTax, 0) 
+ ISNULL(T1.FCommissionFee, 0) 
+ ISNULL(T1.FDeliveryFee, 0) 
+ (CAST(
        (MAX(T1.FPointsGranted) OVER (
            PARTITION BY 
                YEAR(T1.FEstimatedArrivalDate), 
                MONTH(T1.FEstimatedArrivalDate), 
                T1.FOrderId
        ) * 1.0 
         / NULLIF(SUM(T1.FQty) OVER (
             PARTITION BY 
                 YEAR(T1.FEstimatedArrivalDate), 
                 MONTH(T1.FEstimatedArrivalDate), 
                 T1.FOrderId
         ), 0)) 
        * T1.FQty 
        AS DECIMAL(18, 6)
    ) * -1)
+ ISNULL(T1.FGiftWrapPrice,0)-ISNULL(T1.FGiftWrapTax,0)) as FTotal, /*结算金额**/
(ISNULL(t1.FItemPrice, 0) -ISNULL(t1.FItemTax, 0)
+ ISNULL(t1.FShippingPrice, 0) -ISNULL(T1.FShippingTax,0)
+ ISNULL(T1.FItemPromoDiscount, 0) 
+ ISNULL(T1.FShipmentPromoDiscount, 0) 
+ ISNULL(T1.FSalesTax, 0) 
+ ISNULL(T1.FMarketPlacetTax, 0) 
+ ISNULL(T1.FCommissionFee, 0) 
+ ISNULL(T1.FDeliveryFee, 0) 
+ (CAST(
        (MAX(T1.FPointsGranted) OVER (
            PARTITION BY 
                YEAR(T1.FEstimatedArrivalDate), 
                MONTH(T1.FEstimatedArrivalDate), 
                T1.FOrderId
        ) * 1.0 
         / NULLIF(SUM(T1.FQty) OVER (
             PARTITION BY 
                 YEAR(T1.FEstimatedArrivalDate), 
                 MONTH(T1.FEstimatedArrivalDate), 
                 T1.FOrderId
         ), 0)) 
        * T1.FQty 
        AS DECIMAL(18, 6)
    ) * -1)
+ ISNULL(T1.FGiftWrapPrice,0)-ISNULL(T1.FGiftWrapTax,0))  as FReferTotal, /*参考结算金额**/
'Amazon' as FPlatform, /*平台*/
''as FComment, /*备注**/
DATEFROMPARTS(YEAR(t1.FEstimatedArrivalDate), MONTH(t1.FEstimatedArrivalDate), 1) as [FSTARTTIME], /*开始时间**/
EOMONTH(t1.FEstimatedArrivalDate) as [FENDTIME] /*结束时间**/
from T_UG_DELIVERY t1 with(nolock)  
where  FSite='JP' AND   
(FSettlementDate is null or FSettlementDate='1900-01-01'  or  FSettlementDate>='2026-05-01')
and  FEstimatedArrivalDate >= '2026-04-01' AND FEstimatedArrivalDate < '2026-05-01'  and  FSTARTTIME='2026-04-01'


END

---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------

BEGIN /**其他6.窗口①结算报告（是否已经预估）**/

update T1 SET  T1.FIsYg='已预估'  FROM   T_UG_SETTLEMENTREPORT_NEW  T1 
INNER JOIN   T_UG_SETTLEMENTREPORT_YG T2 ON T1.FSITE=T2.FSITE AND  T1.FORDERID=T2.FORDERID AND T1.FSKU=T2.FSKU
WHERE T1.FSITE IN('AU','KSA','UAE','IN','SGD','JP') AND T1.FSTARTTIME='2026-04-01'  AND    T2.FSTARTTIME<'2026-04-01' 

END 

---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------

BEGIN /**其他7.窗口④结算报告_终版**/


DECLARE @FDate VARCHAR(20);

SET @FDate = '2026-04-01';

--整合月结最终版数据																													

INSERT INTO [dbo].[T_UG_SETTLEMENTREPORT_ZB]
(
    FBILLNO, FDOCUMENTSTATUS, FDate, FType, FSite, FOrderId, FSku, FQty,
    FProductSales,
    FShippingPrice,
    FGiftWrapPrice,
    FPromotional,
    FSalesTax,
    FMarketPlacetTax,
    FCommissionFee,
    FDeliveryFee,
    FPointsGranted,
    FOtherTransactionFee,
    FOtherFee,
    FTotal,
    FReferTotal,
    FPlatform, FComment, FStartTime, FEndTime, FDATASOURCECOMMENT
)

--窗口①：同步当月全部负数类型明细
SELECT  
    '' AS FBILLNO,
    'C' AS FDOCUMENTSTATUS,
    [FDATE],
    [FTYPE],
    [FSITE],
    [FORDERID],
    [FSKU],
    [FQTY],
    ISNULL(TRY_CAST([FPRODUCTSALES] AS DECIMAL(18,2)), 0)                /*销售金额*/         AS FProductSales,
    ISNULL(TRY_CAST([FSHIPPINGCREDITS] AS DECIMAL(18,2)), 0)             /*运费*/             AS FShippingPrice,
    ISNULL(TRY_CAST([FGIFTWRAPCREDITS] AS DECIMAL(18,2)), 0)             /*礼品包装税费*/     AS FGiftWrapPrice,
    ISNULL(TRY_CAST([FPROMOTIONAL] AS DECIMAL(18,2)), 0)                 /*折扣额*/           AS FPromotional,
    ISNULL(TRY_CAST([FSALESTAX] AS DECIMAL(18,2)), 0)                    /*代收消费税*/       AS FSalesTax,
    ISNULL(TRY_CAST([FMARKETPLACETAX] AS DECIMAL(18,2)), 0)              /*代缴消费税*/       AS FMarketPlacetTax,
    ISNULL(TRY_CAST([FSELLINGFEE] AS DECIMAL(18,2)), 0)                  /*佣金*/             AS FCommissionFee,
    ISNULL(TRY_CAST([FFBAFEE] AS DECIMAL(18,2)), 0)                      /*配送费*/           AS FDeliveryFee,
    ISNULL(TRY_CAST([FINTEGRALCOST] AS DECIMAL(18,2)), 0)                /*积分费用*/         AS FPointsGranted,
    ISNULL(TRY_CAST([FOTHERTRANSACTIONFEE] AS DECIMAL(18,2)), 0)         /*/*积分费用*/*/     AS FOtherTransactionFee,
    ISNULL(TRY_CAST([FOTHERFEE] AS DECIMAL(18,2)), 0)                    /*其他费用*/         AS FOtherFee,
    ISNULL(TRY_CAST([FTOTAL] AS DECIMAL(18,2)), 0)                       /*结算金额*/         AS FTotal,
    ISNULL(TRY_CAST([FREFERTOTAL] AS DECIMAL(18,2)), 0)                  /*参考结算金额*/     AS FReferTotal,
    'Amazon' AS FPlatform,
    [FComment],
    [FSTARTTIME],
    [FENDTIME],
    [FTYPEDESC] AS [FDATASOURCECOMMENT]
FROM T_UG_SETTLEMENTREPORT_NEW  
WHERE FSTARTTIME = @FDate 
  AND FSITE IN ('AU','JP','KSA','UAE','SGD','IN')  
  AND FTYPEDESC = '负数'

UNION ALL 

--窗口②：同步已匹配预计送达时间为当月的正数类型明细
SELECT  
    '' AS FBILLNO,
    'C' AS FDOCUMENTSTATUS,
    [FDATE],
    [FTYPE],
    [FSITE],
    [FORDERID],
    [FSKU],
    [FQTY],
    ISNULL(TRY_CAST([FPRODUCTSALES] AS DECIMAL(18,2)), 0)                /*销售金额*/         AS FProductSales,
    ISNULL(TRY_CAST([FSHIPPINGCREDITS] AS DECIMAL(18,2)), 0)             /*运费*/             AS FShippingPrice,
    ISNULL(TRY_CAST([FGIFTWRAPCREDITS] AS DECIMAL(18,2)), 0)             /*礼品包装税费*/     AS FGiftWrapPrice,
    ISNULL(TRY_CAST([FPROMOTIONAL] AS DECIMAL(18,2)), 0)                 /*折扣额*/           AS FPromotional,
    ISNULL(TRY_CAST([FSALESTAX] AS DECIMAL(18,2)), 0)                    /*代收消费税*/       AS FSalesTax,
    ISNULL(TRY_CAST([FMARKETPLACETAX] AS DECIMAL(18,2)), 0)              /*代缴消费税*/       AS FMarketPlacetTax,
    ISNULL(TRY_CAST([FSELLINGFEE] AS DECIMAL(18,2)), 0)                  /*佣金*/             AS FCommissionFee,
    ISNULL(TRY_CAST([FFBAFEE] AS DECIMAL(18,2)), 0)                      /*配送费*/           AS FDeliveryFee,
    ISNULL(TRY_CAST([FINTEGRALCOST] AS DECIMAL(18,2)), 0)                /*积分费用*/         AS FPointsGranted,
    ISNULL(TRY_CAST([FOTHERTRANSACTIONFEE] AS DECIMAL(18,2)), 0)         /*/*积分费用*/*/     AS FOtherTransactionFee,
    ISNULL(TRY_CAST([FOTHERFEE] AS DECIMAL(18,2)), 0)                    /*其他费用*/         AS FOtherFee,
    ISNULL(TRY_CAST([FTOTAL] AS DECIMAL(18,2)), 0)                       /*结算金额*/         AS FTotal,
    ISNULL(TRY_CAST([FREFERTOTAL] AS DECIMAL(18,2)), 0)                  /*参考结算金额*/     AS FReferTotal,
    'Amazon' AS FPlatform,
    [FComment],
    '2026-04-01' as [FSTARTTIME],
    '2026-04-30' as [FENDTIME],
    [FTYPEDESC] AS [FDATASOURCECOMMENT]
FROM T_UG_SETTLEMENTREPORT_NEW  
WHERE FSITE IN ('AU','JP','KSA','UAE','SGD','IN')   
  AND FTYPEDESC = '正数'  AND  FIsYg<>'已预估'
  AND FDELIVERYTIME >= '2026-04-01' 
  AND FDELIVERYTIME < '2026-05-01'

UNION ALL 

--窗口③：同步呈现当月预估下推正数应收单明细
SELECT  
    '' AS FBILLNO,
    'C' AS FDOCUMENTSTATUS,
    [FDATE],
    [FTYPE],
    [FSITE],
    [FORDERID],
    [FSKU],
    [FQTY],
    ISNULL(TRY_CAST([FPRODUCTSALES] AS DECIMAL(18,2)), 0)                /*销售金额*/         AS FProductSales,
    ISNULL(TRY_CAST([FShippingPrice] AS DECIMAL(18,2)), 0)               /*运费*/             AS FShippingPrice,
    ISNULL(TRY_CAST([FGiftWrapPrice] AS DECIMAL(18,2)), 0)               /*礼品包装税费*/     AS FGiftWrapPrice,
    ISNULL(TRY_CAST([FPromotional] AS DECIMAL(18,2)), 0)                 /*折扣额*/           AS FPromotional,
    ISNULL(TRY_CAST([FSalesTax] AS DECIMAL(18,2)), 0)                    /*代收消费税*/       AS FSalesTax,
    ISNULL(TRY_CAST([FMarketPlacetTax] AS DECIMAL(18,2)), 0)              /*代缴消费税*/       AS FMarketPlacetTax,
    ISNULL(TRY_CAST([FCommissionFee] AS DECIMAL(18,2)), 0)               /*佣金*/             AS FCommissionFee,
    ISNULL(TRY_CAST([FDeliveryFee] AS DECIMAL(18,2)), 0)                 /*配送费*/           AS FDeliveryFee,
    ISNULL(TRY_CAST([FPointsGranted] AS DECIMAL(18,2)), 0)               /*积分费用*/         AS FPointsGranted,
    ISNULL(TRY_CAST([FOtherTransactionFee] AS DECIMAL(18,2)), 0)         /*/*积分费用*/*/     AS FOtherTransactionFee,
    ISNULL(TRY_CAST([FOtherFee] AS DECIMAL(18,2)), 0)                    /*其他费用*/         AS FOtherFee,
    ISNULL(TRY_CAST([FTotal] AS DECIMAL(18,2)), 0)                       /*结算金额*/         AS FTotal,
    ISNULL(TRY_CAST([FReferTotal] AS DECIMAL(18,2)), 0)                  /*参考结算金额*/     AS FReferTotal,
    'Amazon' AS FPlatform,
    [FComment],
    [FSTARTTIME],
    [FENDTIME],
    '预估' AS [FDATASOURCECOMMENT]
FROM T_UG_SETTLEMENTREPORT_YG 
WHERE FSTARTTIME = @FDate and FSITE in ('AU','JP','KSA','UAE','SGD','IN')   
  AND FTYPE = '正数';


END 

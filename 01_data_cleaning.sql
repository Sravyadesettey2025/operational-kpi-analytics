-- ============================================================
-- 01 - Data Cleaning & ETL Transformations
-- Author: Sravya Desettey | Portfolio Project
-- Description: Cleans raw operational data, handles nulls,
--              standardizes formats, and creates staging views
--              for Power BI consumption.
-- ============================================================

-- ─────────────────────────────────────────
-- STEP 1: Check for data quality issues
-- ─────────────────────────────────────────

-- Find records where actual output exceeds capacity (data error)
SELECT
    f.OperationID,
    u.UnitID,
    u.UnitName,
    u.Capacity,
    f.ActualOutput,
    f.TargetOutput,
    'Output exceeds capacity' AS IssueType
FROM FactOperations f
JOIN DimUnit u ON f.UnitKey = u.UnitKey
WHERE f.ActualOutput > u.Capacity
   OR f.TargetOutput > u.Capacity;

-- Find incidents with no resolution date (still open or data missing)
SELECT
    IncidentID,
    IncidentCode,
    OpenedAt,
    Status
FROM FactIncidents
WHERE ResolvedAt IS NULL AND Status = 'Resolved';

-- Check for orphaned foreign keys
SELECT f.OperationID, f.DateKey
FROM FactOperations f
LEFT JOIN DimDate d ON f.DateKey = d.DateKey
WHERE d.DateKey IS NULL;

-- ─────────────────────────────────────────
-- STEP 2: Fix known data issues
-- ─────────────────────────────────────────

-- Cap output at capacity where data entry errors exist
UPDATE f
SET f.ActualOutput = u.Capacity
FROM FactOperations f
JOIN DimUnit u ON f.UnitKey = u.UnitKey
WHERE f.ActualOutput > u.Capacity;

-- Recalculate UtilizationRate after correction
UPDATE FactOperations
SET UtilizationRate = 
    ROUND(
        ((8.0 - DowntimeHours - PlannedDowntime) / 8.0) * 100,
        2
    )
WHERE DowntimeHours + PlannedDowntime <= 8;

-- ─────────────────────────────────────────
-- STEP 3: Derived columns and enrichment
-- ─────────────────────────────────────────

-- Add a ProductionVariance column to FactOperations
ALTER TABLE FactOperations
ADD ProductionVariancePct AS 
    ROUND(
        CASE 
            WHEN TargetOutput = 0 THEN 0
            ELSE ((ActualOutput - TargetOutput) / TargetOutput) * 100
        END,
        2
    );

-- Classify incident resolution performance
ALTER TABLE FactIncidents
ADD SLAStatus AS (
    CASE
        WHEN ResolvedWithinSLA = 1 THEN 'Met'
        WHEN ResolvedWithinSLA = 0 THEN 'Breached'
        ELSE 'Unknown'
    END
);

-- ─────────────────────────────────────────
-- STEP 4: Create staging views for Power BI
-- ─────────────────────────────────────────

-- View: Operations summary by unit and month
CREATE OR ALTER VIEW vw_OperationsSummaryMonthly AS
SELECT
    d.Year,
    d.MonthNumber,
    d.MonthName,
    d.Quarter,
    d.QuarterName,
    u.UnitID,
    u.UnitName,
    u.UnitType,
    u.Region,
    SUM(f.ActualOutput)        AS TotalActualOutput,
    SUM(f.TargetOutput)        AS TotalTargetOutput,
    SUM(f.DowntimeHours)       AS TotalDowntimeHours,
    SUM(f.PlannedDowntime)     AS TotalPlannedDowntime,
    AVG(f.UtilizationRate)     AS AvgUtilizationRate,
    SUM(f.OperatingCost)       AS TotalOperatingCost,
    ROUND(
        SUM(f.ActualOutput) / NULLIF(SUM(f.TargetOutput), 0) * 100,
        2
    )                          AS OutputAchievementPct
FROM FactOperations f
JOIN DimDate d  ON f.DateKey = d.DateKey
JOIN DimUnit u  ON f.UnitKey = u.UnitKey
GROUP BY
    d.Year, d.MonthNumber, d.MonthName,
    d.Quarter, d.QuarterName,
    u.UnitID, u.UnitName, u.UnitType, u.Region;
GO

-- View: Incident KPIs by unit and priority
CREATE OR ALTER VIEW vw_IncidentKPIs AS
SELECT
    d.Year,
    d.MonthName,
    d.Quarter,
    u.UnitName,
    u.Region,
    p.PriorityName,
    p.SLAHours,
    COUNT(*)                                        AS TotalIncidents,
    SUM(CAST(i.ResolvedWithinSLA AS INT))           AS ResolvedWithinSLA,
    COUNT(*) - SUM(CAST(i.ResolvedWithinSLA AS INT)) AS SLABreaches,
    ROUND(AVG(CAST(DATEDIFF(MINUTE, i.OpenedAt, i.ResolvedAt) AS FLOAT) / 60), 2)
                                                    AS AvgResolutionHours,
    i.IncidentType
FROM FactIncidents i
JOIN DimDate d     ON i.DateKey     = d.DateKey
JOIN DimUnit u     ON i.UnitKey     = u.UnitKey
JOIN DimPriority p ON i.PriorityKey = p.PriorityKey
WHERE i.ResolvedAt IS NOT NULL
GROUP BY
    d.Year, d.MonthName, d.Quarter,
    u.UnitName, u.Region,
    p.PriorityName, p.SLAHours,
    i.IncidentType;
GO

-- View: Executive summary — latest month KPIs
CREATE OR ALTER VIEW vw_ExecutiveSummary AS
WITH LatestMonth AS (
    SELECT MAX(DateKey) AS MaxDate FROM FactOperations
)
SELECT
    u.Region,
    SUM(f.ActualOutput)    AS RegionOutput,
    SUM(f.TargetOutput)    AS RegionTarget,
    SUM(f.DowntimeHours)   AS RegionDowntime,
    SUM(f.OperatingCost)   AS RegionCost,
    COUNT(DISTINCT u.UnitKey) AS ActiveUnits
FROM FactOperations f
JOIN DimUnit u ON f.UnitKey = u.UnitKey
JOIN LatestMonth lm ON f.DateKey = lm.MaxDate
GROUP BY u.Region;
GO

PRINT 'ETL transformations and staging views created successfully.';

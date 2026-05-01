-- ============================================================
-- 02 - KPI Queries for Dashboard Reporting
-- Author: Sravya Desettey | Portfolio Project
-- Description: Business-ready KPI queries that power each
--              dashboard page in the Power BI report.
-- ============================================================

-- ─────────────────────────────────────────
-- KPI 1: Overall Production Achievement %
-- Dashboard Page: Executive Summary
-- ─────────────────────────────────────────

SELECT
    d.Year,
    d.Quarter,
    d.MonthName,
    ROUND(SUM(f.ActualOutput), 0)  AS TotalOutput,
    ROUND(SUM(f.TargetOutput), 0)  AS TotalTarget,
    ROUND(
        SUM(f.ActualOutput) / NULLIF(SUM(f.TargetOutput), 0) * 100,
        1
    )                              AS AchievementPct,
    ROUND(SUM(f.ActualOutput) - SUM(f.TargetOutput), 0) AS VarianceUnits
FROM FactOperations f
JOIN DimDate d ON f.DateKey = d.DateKey
GROUP BY d.Year, d.Quarter, d.MonthName, d.MonthNumber
ORDER BY d.Year, d.MonthNumber;


-- ─────────────────────────────────────────
-- KPI 2: Top 5 and Bottom 5 Performing Units
-- Dashboard Page: Executive Summary
-- ─────────────────────────────────────────

WITH UnitPerformance AS (
    SELECT
        u.UnitName,
        u.Region,
        u.UnitType,
        ROUND(AVG(f.UtilizationRate), 1) AS AvgUtilization,
        ROUND(
            SUM(f.ActualOutput) / NULLIF(SUM(f.TargetOutput), 0) * 100,
            1
        )                                AS AchievementPct,
        RANK() OVER (ORDER BY AVG(f.UtilizationRate) DESC) AS RankDesc,
        RANK() OVER (ORDER BY AVG(f.UtilizationRate) ASC)  AS RankAsc
    FROM FactOperations f
    JOIN DimUnit u ON f.UnitKey = u.UnitKey
    GROUP BY u.UnitName, u.Region, u.UnitType
)
SELECT UnitName, Region, UnitType, AvgUtilization, AchievementPct,
       CASE WHEN RankDesc <= 5 THEN 'Top 5' ELSE 'Bottom 5' END AS Category
FROM UnitPerformance
WHERE RankDesc <= 5 OR RankAsc <= 5
ORDER BY AvgUtilization DESC;


-- ─────────────────────────────────────────
-- KPI 3: Equipment Downtime Analysis
-- Dashboard Page: Equipment Health Monitor
-- ─────────────────────────────────────────

SELECT
    u.UnitName,
    u.UnitType,
    u.Region,
    d.MonthName,
    d.Year,
    SUM(f.DowntimeHours)   AS UnplannedDowntime,
    SUM(f.PlannedDowntime) AS PlannedDowntime,
    SUM(f.DowntimeHours + f.PlannedDowntime) AS TotalDowntime,
    ROUND(
        SUM(f.DowntimeHours) / (COUNT(*) * 8.0) * 100,
        2
    )                      AS UnplannedDowntimePct
FROM FactOperations f
JOIN DimUnit u ON f.UnitKey = u.UnitKey
JOIN DimDate d ON f.DateKey = d.DateKey
GROUP BY u.UnitName, u.UnitType, u.Region, d.MonthName, d.MonthNumber, d.Year
ORDER BY UnplannedDowntime DESC;


-- ─────────────────────────────────────────
-- KPI 4: Mean Time Between Failures (MTBF)
-- Dashboard Page: Equipment Health Monitor
-- ─────────────────────────────────────────

WITH IncidentsByUnit AS (
    SELECT
        u.UnitName,
        d.Year,
        COUNT(*) AS IncidentCount,
        -- Total operating hours in year per unit (approximated)
        (365 * 24) - SUM(op.DowntimeHours) AS OperatingHours
    FROM FactIncidents i
    JOIN DimUnit u  ON i.UnitKey  = u.UnitKey
    JOIN DimDate d  ON i.DateKey  = d.DateKey
    JOIN FactOperations op ON op.UnitKey = i.UnitKey
    WHERE i.IncidentType = 'Equipment Failure'
    GROUP BY u.UnitName, d.Year
)
SELECT
    UnitName,
    Year,
    IncidentCount,
    ROUND(CAST(OperatingHours AS FLOAT) / NULLIF(IncidentCount, 0), 1) AS MTBF_Hours
FROM IncidentsByUnit
ORDER BY MTBF_Hours ASC;


-- ─────────────────────────────────────────
-- KPI 5: SLA Compliance Rate by Priority
-- Dashboard Page: Incident & Maintenance Tracker
-- ─────────────────────────────────────────

SELECT
    p.PriorityName,
    p.SLAHours                                       AS TargetResolutionHrs,
    COUNT(*)                                         AS TotalIncidents,
    SUM(CAST(i.ResolvedWithinSLA AS INT))            AS ResolvedWithinSLA,
    COUNT(*) - SUM(CAST(i.ResolvedWithinSLA AS INT)) AS SLABreaches,
    ROUND(
        SUM(CAST(i.ResolvedWithinSLA AS FLOAT)) / COUNT(*) * 100,
        1
    )                                                AS SLACompliancePct,
    ROUND(AVG(
        CAST(DATEDIFF(MINUTE, i.OpenedAt, i.ResolvedAt) AS FLOAT) / 60
    ), 1)                                            AS AvgActualResolutionHrs
FROM FactIncidents i
JOIN DimPriority p ON i.PriorityKey = p.PriorityKey
WHERE i.Status = 'Resolved'
GROUP BY p.PriorityName, p.SLAHours, p.PriorityKey
ORDER BY p.PriorityKey;


-- ─────────────────────────────────────────
-- KPI 6: Incident Volume Trend (MoM)
-- Dashboard Page: Incident & Maintenance Tracker
-- ─────────────────────────────────────────

SELECT
    d.Year,
    d.MonthNumber,
    d.MonthName,
    i.IncidentType,
    COUNT(*)                                         AS IncidentCount,
    SUM(CAST(i.ResolvedWithinSLA AS INT))            AS ResolvedOnTime,
    LAG(COUNT(*)) OVER (
        PARTITION BY i.IncidentType
        ORDER BY d.Year, d.MonthNumber
    )                                                AS PreviousMonthCount,
    COUNT(*) - LAG(COUNT(*)) OVER (
        PARTITION BY i.IncidentType
        ORDER BY d.Year, d.MonthNumber
    )                                                AS MoMChange
FROM FactIncidents i
JOIN DimDate d ON i.DateKey = d.DateKey
GROUP BY d.Year, d.MonthNumber, d.MonthName, i.IncidentType
ORDER BY d.Year, d.MonthNumber;


-- ─────────────────────────────────────────
-- KPI 7: Operating Cost Efficiency
-- Dashboard Page: Operational Efficiency
-- ─────────────────────────────────────────

SELECT
    u.UnitName,
    u.UnitType,
    u.Region,
    d.Year,
    d.MonthName,
    SUM(f.OperatingCost)  AS TotalCost,
    SUM(f.ActualOutput)   AS TotalOutput,
    ROUND(
        SUM(f.OperatingCost) / NULLIF(SUM(f.ActualOutput), 0),
        4
    )                     AS CostPerUnit,
    AVG(f.UtilizationRate) AS AvgUtilization
FROM FactOperations f
JOIN DimUnit u ON f.UnitKey = u.UnitKey
JOIN DimDate d ON f.DateKey = d.DateKey
GROUP BY u.UnitName, u.UnitType, u.Region, d.Year, d.MonthName, d.MonthNumber
ORDER BY CostPerUnit ASC;


-- ─────────────────────────────────────────
-- KPI 8: Shift Performance Comparison
-- Dashboard Page: Operational Efficiency
-- ─────────────────────────────────────────

SELECT
    s.ShiftName,
    u.Region,
    COUNT(*)                        AS ShiftRecords,
    ROUND(AVG(f.ActualOutput), 0)   AS AvgOutput,
    ROUND(AVG(f.UtilizationRate), 1) AS AvgUtilization,
    ROUND(AVG(f.DowntimeHours), 2)  AS AvgDowntime,
    ROUND(AVG(f.OperatingCost), 0)  AS AvgCost
FROM FactOperations f
JOIN DimShift s ON f.ShiftKey = s.ShiftKey
JOIN DimUnit  u ON f.UnitKey  = u.UnitKey
GROUP BY s.ShiftName, u.Region
ORDER BY s.ShiftName, u.Region;

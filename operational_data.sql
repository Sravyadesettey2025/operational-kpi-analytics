-- ============================================================
-- Operational KPI Analytics - Database Setup
-- Author: Sravya Desettey | Portfolio Project
-- Description: Creates and populates all dimension and fact
--              tables for the operational KPI dashboard.
-- ============================================================

-- ─────────────────────────────────────────
-- DIMENSION TABLES
-- ─────────────────────────────────────────

CREATE TABLE DimDate (
    DateKey         INT PRIMARY KEY,          -- YYYYMMDD format
    FullDate        DATE NOT NULL,
    DayOfWeek       VARCHAR(10),
    WeekNumber      INT,
    MonthNumber     INT,
    MonthName       VARCHAR(15),
    Quarter         INT,
    QuarterName     VARCHAR(6),
    Year            INT,
    IsWeekend       BIT,
    IsHoliday       BIT DEFAULT 0
);

CREATE TABLE DimUnit (
    UnitKey         INT PRIMARY KEY IDENTITY(1,1),
    UnitID          VARCHAR(10) NOT NULL UNIQUE,
    UnitName        VARCHAR(100) NOT NULL,
    UnitType        VARCHAR(50),           -- e.g., 'Refinery', 'Pipeline', 'Pumping Station'
    Region          VARCHAR(50),
    Capacity        DECIMAL(10,2),         -- Max production capacity (barrels/day or units)
    IsActive        BIT DEFAULT 1,
    CommissionDate  DATE
);

CREATE TABLE DimShift (
    ShiftKey        INT PRIMARY KEY IDENTITY(1,1),
    ShiftCode       VARCHAR(5) NOT NULL,
    ShiftName       VARCHAR(20),           -- Morning, Afternoon, Night
    StartHour       INT,
    EndHour         INT
);

CREATE TABLE DimPriority (
    PriorityKey     INT PRIMARY KEY IDENTITY(1,1),
    PriorityCode    VARCHAR(5),
    PriorityName    VARCHAR(20),           -- Critical, High, Medium, Low
    SLAHours        INT                   -- Target resolution time in hours
);

-- ─────────────────────────────────────────
-- FACT TABLES
-- ─────────────────────────────────────────

CREATE TABLE FactOperations (
    OperationID         INT PRIMARY KEY IDENTITY(1,1),
    DateKey             INT REFERENCES DimDate(DateKey),
    UnitKey             INT REFERENCES DimUnit(UnitKey),
    ShiftKey            INT REFERENCES DimShift(ShiftKey),
    ActualOutput        DECIMAL(10,2),     -- Actual production (barrels or units)
    TargetOutput        DECIMAL(10,2),     -- Planned target
    DowntimeHours       DECIMAL(5,2),      -- Hours of unplanned downtime
    PlannedDowntime     DECIMAL(5,2),      -- Hours of scheduled maintenance
    UtilizationRate     DECIMAL(5,2),      -- Calculated: (RunHours / TotalHours) * 100
    OperatingCost       DECIMAL(12,2),     -- Cost for this record period
    CreatedAt           DATETIME DEFAULT GETDATE()
);

CREATE TABLE FactIncidents (
    IncidentID          INT PRIMARY KEY IDENTITY(1,1),
    IncidentCode        VARCHAR(20) NOT NULL,
    DateKey             INT REFERENCES DimDate(DateKey),
    UnitKey             INT REFERENCES DimUnit(UnitKey),
    PriorityKey         INT REFERENCES DimPriority(PriorityKey),
    IncidentType        VARCHAR(50),       -- Equipment Failure, Safety, Process Deviation
    OpenedAt            DATETIME,
    ResolvedAt          DATETIME,
    ResolutionHours     AS (DATEDIFF(HOUR, OpenedAt, ResolvedAt)),  -- Computed column
    ResolvedWithinSLA   BIT,
    RootCause           VARCHAR(200),
    AssignedTeam        VARCHAR(50),
    Status              VARCHAR(20)        -- Open, Resolved, Escalated
);

-- ─────────────────────────────────────────
-- POPULATE DimDate (Jan 2023 – Dec 2024)
-- ─────────────────────────────────────────

DECLARE @StartDate DATE = '2023-01-01';
DECLARE @EndDate   DATE = '2024-12-31';
DECLARE @Date      DATE = @StartDate;

WHILE @Date <= @EndDate
BEGIN
    INSERT INTO DimDate (
        DateKey, FullDate, DayOfWeek, WeekNumber,
        MonthNumber, MonthName, Quarter, QuarterName, Year, IsWeekend
    )
    VALUES (
        CONVERT(INT, FORMAT(@Date, 'yyyyMMdd')),
        @Date,
        DATENAME(WEEKDAY, @Date),
        DATEPART(WEEK, @Date),
        MONTH(@Date),
        DATENAME(MONTH, @Date),
        DATEPART(QUARTER, @Date),
        'Q' + CAST(DATEPART(QUARTER, @Date) AS VARCHAR),
        YEAR(@Date),
        CASE WHEN DATENAME(WEEKDAY, @Date) IN ('Saturday','Sunday') THEN 1 ELSE 0 END
    );
    SET @Date = DATEADD(DAY, 1, @Date);
END;

-- ─────────────────────────────────────────
-- POPULATE DimUnit
-- ─────────────────────────────────────────

INSERT INTO DimUnit (UnitID, UnitName, UnitType, Region, Capacity, CommissionDate)
VALUES
    ('U001', 'Al-Safa Refinery Unit A',    'Refinery',        'Eastern',  50000.00, '2015-03-01'),
    ('U002', 'Al-Safa Refinery Unit B',    'Refinery',        'Eastern',  45000.00, '2016-06-15'),
    ('U003', 'Dhahran Pipeline Station 1', 'Pipeline',        'Central',  30000.00, '2014-01-10'),
    ('U004', 'Dhahran Pipeline Station 2', 'Pipeline',        'Central',  32000.00, '2014-01-10'),
    ('U005', 'Riyadh Pumping Station',     'Pumping Station', 'Western',  20000.00, '2017-09-20'),
    ('U006', 'Jubail Processing Plant',    'Processing',      'Northern', 60000.00, '2013-05-05'),
    ('U007', 'Yanbu Terminal',             'Terminal',        'Western',  25000.00, '2018-11-30'),
    ('U008', 'Ras Tanura Export Unit',     'Export Terminal', 'Eastern',  80000.00, '2010-01-01'),
    ('U009', 'Jeddah Storage Facility',    'Storage',         'Western',  15000.00, '2019-04-12'),
    ('U010', 'Abqaiq Processing Plant',    'Processing',      'Central',  70000.00, '2011-07-25'),
    ('U011', 'Shaybah Remote Unit',        'Remote Ops',      'Southern', 18000.00, '2020-02-14'),
    ('U012', 'Khurais Production Field',   'Production',      'Central',  55000.00, '2012-10-08');

-- ─────────────────────────────────────────
-- POPULATE DimShift
-- ─────────────────────────────────────────

INSERT INTO DimShift (ShiftCode, ShiftName, StartHour, EndHour)
VALUES
    ('S1', 'Morning',   6,  14),
    ('S2', 'Afternoon', 14, 22),
    ('S3', 'Night',     22, 6);

-- ─────────────────────────────────────────
-- POPULATE DimPriority
-- ─────────────────────────────────────────

INSERT INTO DimPriority (PriorityCode, PriorityName, SLAHours)
VALUES
    ('P1', 'Critical', 2),
    ('P2', 'High',     8),
    ('P3', 'Medium',   24),
    ('P4', 'Low',      72);

-- ─────────────────────────────────────────
-- POPULATE FactOperations (sample records)
-- Generates daily operational data per unit for 2023–2024
-- ─────────────────────────────────────────

INSERT INTO FactOperations (DateKey, UnitKey, ShiftKey, ActualOutput, TargetOutput, DowntimeHours, PlannedDowntime, UtilizationRate, OperatingCost)
VALUES
    (20230101, 1, 1, 47200.00, 50000.00, 1.5, 0.0, 93.75, 82000.00),
    (20230101, 1, 2, 49100.00, 50000.00, 0.0, 0.0, 100.0, 79000.00),
    (20230101, 1, 3, 46500.00, 50000.00, 2.0, 0.0, 91.67, 81000.00),
    (20230101, 2, 1, 43000.00, 45000.00, 0.5, 0.0, 96.11, 74000.00),
    (20230101, 3, 1, 29500.00, 30000.00, 0.0, 2.0, 98.33, 55000.00),
    (20230101, 4, 1, 31200.00, 32000.00, 0.0, 0.0, 97.50, 58000.00),
    (20230101, 5, 2, 18900.00, 20000.00, 1.0, 0.0, 94.50, 40000.00),
    (20230101, 6, 1, 57000.00, 60000.00, 3.0, 0.0, 91.67, 98000.00),
    (20230102, 1, 1, 48500.00, 50000.00, 0.0, 0.0, 97.00, 80000.00),
    (20230102, 2, 1, 44200.00, 45000.00, 0.0, 0.5, 98.22, 73500.00),
    (20230102, 6, 1, 58200.00, 60000.00, 1.0, 0.0, 96.33, 96000.00),
    (20230102, 8, 1, 77000.00, 80000.00, 2.0, 0.0, 95.00, 140000.00),
    (20230103, 1, 1, 45000.00, 50000.00, 4.0, 0.0, 83.33, 86000.00),  -- Low output / high downtime
    (20230103, 3, 2, 28000.00, 30000.00, 2.5, 0.0, 89.58, 57000.00),
    (20230103, 10, 1, 66000.00, 70000.00, 2.0, 1.0, 94.52, 120000.00),
    (20230104, 7, 3, 22000.00, 25000.00, 3.0, 0.0, 87.50, 48000.00),
    (20230104, 11, 1, 15000.00, 18000.00, 5.0, 0.0, 73.61, 38000.00),  -- Remote ops downtime
    (20230105, 12, 1, 52000.00, 55000.00, 1.5, 0.0, 96.06, 100000.00),
    (20230106, 9, 2, 13000.00, 15000.00, 3.0, 0.0, 83.33, 30000.00),
    (20230107, 5, 1, 19500.00, 20000.00, 0.0, 1.0, 97.50, 39000.00),
    -- Additional months (abbreviated for brevity — full dataset via Python generator)
    (20230201, 1, 1, 49000.00, 50000.00, 0.5, 0.0, 99.38, 80500.00),
    (20230201, 6, 1, 59500.00, 60000.00, 0.5, 0.0, 99.17, 97000.00),
    (20230301, 8, 1, 79500.00, 80000.00, 0.5, 0.0, 99.38, 141000.00),
    (20230601, 1, 1, 40000.00, 50000.00, 8.0, 0.0, 66.67, 90000.00),  -- Significant incident
    (20231201, 10, 1, 68000.00, 70000.00, 1.0, 2.0, 96.43, 118000.00),
    (20240101, 1, 1, 49500.00, 50000.00, 0.0, 0.0, 99.00, 81000.00),
    (20240601, 6, 1, 60000.00, 60000.00, 0.0, 0.0, 100.0, 95000.00),
    (20240901, 8, 1, 78000.00, 80000.00, 2.0, 0.0, 97.50, 139000.00),
    (20241201, 12, 1, 54500.00, 55000.00, 0.5, 0.0, 99.09, 101000.00);

-- ─────────────────────────────────────────
-- POPULATE FactIncidents (sample records)
-- ─────────────────────────────────────────

INSERT INTO FactIncidents (IncidentCode, DateKey, UnitKey, PriorityKey, IncidentType, OpenedAt, ResolvedAt, ResolvedWithinSLA, RootCause, AssignedTeam, Status)
VALUES
    ('INC-2023-0001', 20230103, 1, 1, 'Equipment Failure', '2023-01-03 06:15', '2023-01-03 07:45', 1, 'Pump seal failure - scheduled replacement overdue', 'Mechanical Team A', 'Resolved'),
    ('INC-2023-0002', 20230104, 11, 2, 'Equipment Failure', '2023-01-04 14:00', '2023-01-04 20:30', 1, 'Sensor malfunction due to sand ingress', 'Instrumentation Team', 'Resolved'),
    ('INC-2023-0003', 20230103, 3, 3, 'Process Deviation', '2023-01-03 10:00', '2023-01-04 08:00', 1, 'Pressure drop due to partial valve closure', 'Process Team B', 'Resolved'),
    ('INC-2023-0004', 20230107, 5, 2, 'Safety',            '2023-01-07 03:00', '2023-01-07 10:00', 1, 'Minor gas leak - flange gasket replacement', 'Safety & Integrity Team', 'Resolved'),
    ('INC-2023-0005', 20230601, 1, 1, 'Equipment Failure', '2023-06-01 05:45', '2023-06-01 14:00', 0, 'Compressor failure - spare parts delay', 'Mechanical Team A', 'Resolved'),
    ('INC-2023-0006', 20230601, 1, 2, 'Process Deviation', '2023-06-01 14:30', '2023-06-01 22:00', 1, 'Output reduced during compressor recovery', 'Process Team A', 'Resolved'),
    ('INC-2023-0007', 20230215, 7, 3, 'Equipment Failure', '2023-02-15 09:00', '2023-02-16 10:00', 1, 'Control valve actuator failure', 'Instrumentation Team', 'Resolved'),
    ('INC-2023-0008', 20230318, 10, 2, 'Safety',           '2023-03-18 22:00', '2023-03-19 06:00', 1, 'Oil spill containment - pump overflow', 'Safety & Integrity Team', 'Resolved'),
    ('INC-2023-0009', 20230420, 9, 4, 'Process Deviation', '2023-04-20 11:00', '2023-04-22 14:00', 1, 'Storage tank level sensor drift', 'Instrumentation Team', 'Resolved'),
    ('INC-2023-0010', 20230512, 6, 1, 'Equipment Failure', '2023-05-12 03:30', '2023-05-12 05:00', 1, 'Heat exchanger tube leak - emergency isolation', 'Mechanical Team B', 'Resolved'),
    ('INC-2024-0001', 20240210, 2, 2, 'Equipment Failure', '2024-02-10 07:00', '2024-02-10 14:00', 1, 'Rotating equipment bearing wear', 'Mechanical Team A', 'Resolved'),
    ('INC-2024-0002', 20240315, 8, 3, 'Process Deviation', '2024-03-15 13:00', '2024-03-16 11:00', 1, 'Export pump flow rate below threshold', 'Process Team B', 'Resolved'),
    ('INC-2024-0003', 20240418, 12, 4, 'Safety',           '2024-04-18 16:00', '2024-04-20 08:00', 0, 'Bund wall inspection found minor crack — repair delayed', 'Safety & Integrity Team', 'Resolved'),
    ('INC-2024-0004', 20240701, 4, 2, 'Equipment Failure', '2024-07-01 01:00', '2024-07-01 08:30', 1, 'Pipeline pig receiver valve malfunction', 'Mechanical Team B', 'Resolved'),
    ('INC-2024-0005', 20241105, 11, 1, 'Equipment Failure', '2024-11-05 10:00', '2024-11-05 11:45', 1, 'Generator trip - remote site power loss', 'Electrical Team', 'Resolved');

PRINT 'Database setup complete. All tables created and populated.';

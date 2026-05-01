# Data Model Documentation
### Operational KPI Analytics Dashboard

---

## Schema Type: Star Schema

The data model follows a **star schema** design — a central fact table surrounded by dimension tables. This pattern is optimized for Power BI's VertiPaq engine and enables fast DAX query execution across large datasets.

---

## Entity Relationship Overview

```
DimDate ──────────────────────────────────────────────┐
                                                       │
DimUnit ──────────────── FactOperations ───────────────┤
                                  │                    │
DimShift ─────────────────────────┘                    │
                                                       │
DimUnit ──────────────── FactIncidents ────────────────┤
                                  │                    │
DimPriority ──────────────────────┘                    │
                                                       │
DimDate ───────────────────────────────────────────────┘
```

Both fact tables share `DimDate` and `DimUnit` as common dimensions, allowing cross-filtering between operational data and incident data.

---

## Table Definitions

### DimDate — Date Dimension

| Column | Type | Description |
|---|---|---|
| DateKey | INT (PK) | YYYYMMDD format — joins to fact tables |
| FullDate | DATE | Actual date value |
| DayOfWeek | VARCHAR | Monday, Tuesday... |
| WeekNumber | INT | ISO week number |
| MonthNumber | INT | 1–12 |
| MonthName | VARCHAR | January, February... |
| Quarter | INT | 1–4 |
| QuarterName | VARCHAR | Q1, Q2, Q3, Q4 |
| Year | INT | Calendar year |
| IsWeekend | BIT | 1 = Saturday or Sunday |
| IsHoliday | BIT | 1 = Public holiday (extend as needed) |

**Power BI tip**: Mark this table as a Date Table in Power BI (right-click → Mark as Date Table → FullDate) to enable time intelligence DAX functions like DATESYTD, PREVIOUSMONTH, and SAMEPERIODLASTYEAR.

---

### DimUnit — Production Unit Dimension

| Column | Type | Description |
|---|---|---|
| UnitKey | INT (PK) | Surrogate key |
| UnitID | VARCHAR | Business key (e.g., U001) |
| UnitName | VARCHAR | Full descriptive name |
| UnitType | VARCHAR | Refinery, Pipeline, Processing, etc. |
| Region | VARCHAR | Eastern, Western, Central, Northern, Southern |
| Capacity | DECIMAL | Maximum output capacity (barrels/day or equivalent) |
| IsActive | BIT | 1 = currently operational |
| CommissionDate | DATE | Date unit came online |

---

### DimShift — Work Shift Dimension

| Column | Type | Description |
|---|---|---|
| ShiftKey | INT (PK) | Surrogate key |
| ShiftCode | VARCHAR | S1, S2, S3 |
| ShiftName | VARCHAR | Morning, Afternoon, Night |
| StartHour | INT | Shift start (24h format) |
| EndHour | INT | Shift end (24h format) |

---

### DimPriority — Incident Priority Dimension

| Column | Type | Description |
|---|---|---|
| PriorityKey | INT (PK) | Surrogate key |
| PriorityCode | VARCHAR | P1, P2, P3, P4 |
| PriorityName | VARCHAR | Critical, High, Medium, Low |
| SLAHours | INT | Target resolution time in hours |

---

### FactOperations — Core Operational Fact Table

**Grain**: One record per production unit, per shift, per day.

| Column | Type | Description |
|---|---|---|
| OperationID | INT (PK) | Surrogate key |
| DateKey | INT (FK) | Links to DimDate |
| UnitKey | INT (FK) | Links to DimUnit |
| ShiftKey | INT (FK) | Links to DimShift |
| ActualOutput | DECIMAL | Actual production output in barrels/units |
| TargetOutput | DECIMAL | Planned production target |
| DowntimeHours | DECIMAL | Unplanned downtime in hours (0–8) |
| PlannedDowntime | DECIMAL | Scheduled maintenance downtime in hours |
| UtilizationRate | DECIMAL | % of shift time in productive operation |
| OperatingCost | DECIMAL | Total cost for this shift-unit period |
| ProductionVariancePct | DECIMAL | Computed: (Actual - Target) / Target × 100 |

---

### FactIncidents — Incident Tracking Fact Table

**Grain**: One record per incident.

| Column | Type | Description |
|---|---|---|
| IncidentID | INT (PK) | Surrogate key |
| IncidentCode | VARCHAR | Human-readable ID (e.g., INC-2023-0001) |
| DateKey | INT (FK) | Links to DimDate (incident open date) |
| UnitKey | INT (FK) | Links to DimUnit |
| PriorityKey | INT (FK) | Links to DimPriority |
| IncidentType | VARCHAR | Equipment Failure, Process Deviation, Safety |
| OpenedAt | DATETIME | Exact timestamp when incident was raised |
| ResolvedAt | DATETIME | Exact timestamp when incident was closed |
| ResolutionHours | DECIMAL | Computed: DATEDIFF(HOUR, OpenedAt, ResolvedAt) |
| ResolvedWithinSLA | BIT | 1 = resolved before SLA deadline |
| RootCause | VARCHAR | Description of identified root cause |
| AssignedTeam | VARCHAR | Team responsible for resolution |
| Status | VARCHAR | Open, Resolved, Escalated |
| SLAStatus | VARCHAR | Computed: Met / Breached |

---

## Power BI Relationship Configuration

Set the following relationships in Power BI Model View:

| From Table | Column | To Table | Column | Cardinality | Direction |
|---|---|---|---|---|---|
| FactOperations | DateKey | DimDate | DateKey | Many-to-One | Single |
| FactOperations | UnitKey | DimUnit | UnitKey | Many-to-One | Single |
| FactOperations | ShiftKey | DimShift | ShiftKey | Many-to-One | Single |
| FactIncidents | DateKey | DimDate | DateKey | Many-to-One | Single |
| FactIncidents | UnitKey | DimUnit | UnitKey | Many-to-One | Single |
| FactIncidents | PriorityKey | DimPriority | PriorityKey | Many-to-One | Single |

**Important**: Keep all relationships as **single-directional**. Bidirectional filters can cause ambiguity in DAX and slow query performance on large datasets.

---

## Power Query (M) — Key Transformation Steps

When loading CSV files into Power BI, apply these transformations:

```m
// In Power Query for fact_operations.csv
let
    Source = Csv.Document(...),
    PromotedHeaders = Table.PromoteHeaders(Source),
    // Cast numeric columns
    TypedTable = Table.TransformColumnTypes(PromotedHeaders, {
        {"ActualOutput",    type number},
        {"TargetOutput",    type number},
        {"DowntimeHours",   type number},
        {"UtilizationRate", type number},
        {"OperatingCost",   type number},
        {"DateKey",         Int64.Type}
    }),
    // Add variance column
    AddedVariance = Table.AddColumn(TypedTable, "VariancePct",
        each if [TargetOutput] = 0 then 0
             else ([ActualOutput] - [TargetOutput]) / [TargetOutput] * 100,
        type number)
in
    AddedVariance
```

---

## Design Decisions

**Why DateKey as INT (YYYYMMDD)?**
Integer keys perform faster than DATE joins in large fact tables. The format is also human-readable when debugging.

**Why separate FactIncidents instead of joining to FactOperations?**
Incidents have a different grain (per event) vs. operations (per shift). Keeping them separate avoids many-to-many complexity and allows independent filtering.

**Why surrogate keys instead of natural keys?**
Surrogate keys insulate the model from upstream system changes. If a unit is renamed or re-coded, only the dimension table changes — all fact records remain valid.

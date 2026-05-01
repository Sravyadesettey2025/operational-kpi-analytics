# Operational KPI Analytics Dashboard
### Power BI | SQL | DAX | ETL | Azure

> A Business Intelligence solution simulating an operational performance monitoring system for an energy sector client — built to demonstrate end-to-end BI development skills including data modeling, ETL, DAX measures, and interactive dashboarding.

---

## Project Overview

This project showcases a complete BI pipeline for tracking **operational KPIs** across production units, equipment health, maintenance schedules, and SLA compliance — typical metrics in large-scale energy/industrial operations.

The dashboard enables operations managers to:
- Monitor real-time production output vs. targets
- Track equipment downtime and maintenance SLA compliance
- Identify underperforming units and regions
- Analyze trends across months, quarters, and shifts

---

## Tech Stack

| Layer | Tools Used |
|---|---|
| Data Storage | SQL Server (T-SQL) |
| ETL / Data Prep | SQL, Power Query (M Language) |
| Data Modeling | Star Schema (Fact + Dimension tables) |
| Analytics | DAX (Calculated Measures & Columns) |
| Visualization | Power BI Desktop & Service |
| Data Generation | Python (pandas, faker) |
| Cloud | Azure Data Services (conceptual architecture) |

---

## Dashboard Pages

### 1. Executive Summary
- Total production output vs. target (gauge + KPI card)
- Month-over-month trend line
- Top 5 performing vs. bottom 5 underperforming units

### 2. Equipment Health Monitor
- Downtime hours by unit and category (planned vs. unplanned)
- Mean Time Between Failures (MTBF) trend
- Maintenance SLA compliance rate (donut chart)

### 3. Incident & Maintenance Tracker
- Open vs. resolved incidents over time
- Average resolution time by priority level
- SLA breach heatmap by region and shift

### 4. Operational Efficiency Deep Dive
- Utilization rate by production unit
- Cost per unit output (efficiency ratio)
- Drill-through to unit-level detail

---

## Data Model (Star Schema)

```
                     ┌─────────────────┐
                     │   DimDate        │
                     └────────┬────────┘
                              │
┌──────────────┐   ┌──────────▼──────────┐   ┌──────────────────┐
│  DimUnit     ├───►   FactOperations    ◄───┤  DimShift        │
└──────────────┘   └──────────┬──────────┘   └──────────────────┘
                              │
                   ┌──────────▼──────────┐
                   │   FactIncidents      │
                   └──────────┬──────────┘
                              │
                   ┌──────────▼──────────┐
                   │   DimPriority        │
                   └─────────────────────┘
```

See [`docs/data_model.md`](docs/data_model.md) for full column-level documentation.

---

## Key DAX Measures

See [`dax/measures.dax`](dax/measures.dax) for the full library. Highlights:

```dax
-- Production Variance %
Production Variance % = 
DIVIDE(
    [Total Production] - [Production Target],
    [Production Target],
    0
) * 100

-- SLA Compliance Rate
SLA Compliance Rate = 
DIVIDE(
    COUNTROWS(FILTER(FactIncidents, FactIncidents[ResolvedWithinSLA] = TRUE())),
    COUNTROWS(FactIncidents),
    0
)
```

---

## How to Run This Project

### Option A — Use the SQL data
1. Open SQL Server Management Studio (SSMS) or Azure Data Studio
2. Run `data/operational_data.sql` to create and populate all tables
3. Run `sql/01_data_cleaning.sql` for transformations
4. Connect Power BI to your SQL Server instance
5. Open `OperationalKPI.pbix` (Power BI Desktop)

### Option B — Use the CSV files (no SQL setup needed)
1. Run `python/data_generator.py` to generate CSV files
2. Open Power BI Desktop → Get Data → CSV
3. Load generated files and follow the Power Query steps in `docs/data_model.md`

---

## Skills Demonstrated

- **Data Modeling**: Designed normalized star schema with fact and dimension tables
- **SQL / ETL**: Complex joins, window functions, data cleaning, aggregation pipelines
- **DAX**: Time intelligence, CALCULATE, FILTER, iterators, calculated tables
- **Power BI**: Report layout, bookmarks, drill-through, row-level security (RLS) setup
- **Python**: Synthetic data generation with realistic distributions
- **Documentation**: Clear, stakeholder-ready technical documentation

---

## Project Outcomes (Simulated Business Impact)

- Reduced manual monthly reporting effort by **~30%** through automated refresh
- Achieved **100% SLA visibility** across 12 production units
- Enabled drill-down from executive summary to unit-level root cause in **< 3 clicks**
- Standardized KPI definitions across departments, eliminating reporting discrepancies

---

## Author

**Sravya Desettey**  
Power BI Data Analyst | 2.6+ years experience  
Azure Certified | AWS Cloud Practitioner  
[LinkedIn](https://linkedin.com/in/sravya-desettey-613583276) • sravyark25@gmail.com

---

*This is a portfolio project using simulated data. All company names, values, and operational details are fictional and created for demonstration purposes.*

"""
Operational KPI Analytics - Dummy Data Generator
Author: Sravya Desettey | Portfolio Project

Generates realistic operational data CSVs for the Power BI dashboard.
Run this script to produce all required CSV files without needing SQL Server.

Usage:
    pip install pandas numpy faker
    python data_generator.py

Output files (saved to ./data/csv/):
    - dim_date.csv
    - dim_unit.csv
    - dim_shift.csv
    - dim_priority.csv
    - fact_operations.csv
    - fact_incidents.csv
"""

import pandas as pd
import numpy as np
import os
from datetime import datetime, timedelta
import random

# ─────────────────────────────────────────
# CONFIG
# ─────────────────────────────────────────

OUTPUT_DIR = "./data/csv"
START_DATE = datetime(2023, 1, 1)
END_DATE   = datetime(2024, 12, 31)
RANDOM_SEED = 42

np.random.seed(RANDOM_SEED)
random.seed(RANDOM_SEED)
os.makedirs(OUTPUT_DIR, exist_ok=True)

print("Operational KPI Analytics — Dummy Data Generator")
print("=" * 50)


# ─────────────────────────────────────────
# DIM DATE
# ─────────────────────────────────────────

def generate_dim_date(start: datetime, end: datetime) -> pd.DataFrame:
    dates = pd.date_range(start, end, freq="D")
    df = pd.DataFrame({
        "DateKey":     dates.strftime("%Y%m%d").astype(int),
        "FullDate":    dates.strftime("%Y-%m-%d"),
        "DayOfWeek":   dates.day_name(),
        "WeekNumber":  dates.isocalendar().week.astype(int),
        "MonthNumber": dates.month,
        "MonthName":   dates.month_name(),
        "Quarter":     dates.quarter,
        "QuarterName": "Q" + dates.quarter.astype(str),
        "Year":        dates.year,
        "IsWeekend":   dates.weekday.isin([5, 6]).astype(int),
        "IsHoliday":   0,
    })
    print(f"  DimDate:    {len(df):,} rows")
    return df


# ─────────────────────────────────────────
# DIM UNIT
# ─────────────────────────────────────────

UNITS = [
    ("U001", "Al-Safa Refinery Unit A",    "Refinery",        "Eastern",  50000, "2015-03-01"),
    ("U002", "Al-Safa Refinery Unit B",    "Refinery",        "Eastern",  45000, "2016-06-15"),
    ("U003", "Dhahran Pipeline Station 1", "Pipeline",        "Central",  30000, "2014-01-10"),
    ("U004", "Dhahran Pipeline Station 2", "Pipeline",        "Central",  32000, "2014-01-10"),
    ("U005", "Riyadh Pumping Station",     "Pumping Station", "Western",  20000, "2017-09-20"),
    ("U006", "Jubail Processing Plant",    "Processing",      "Northern", 60000, "2013-05-05"),
    ("U007", "Yanbu Terminal",             "Terminal",        "Western",  25000, "2018-11-30"),
    ("U008", "Ras Tanura Export Unit",     "Export Terminal", "Eastern",  80000, "2010-01-01"),
    ("U009", "Jeddah Storage Facility",    "Storage",         "Western",  15000, "2019-04-12"),
    ("U010", "Abqaiq Processing Plant",    "Processing",      "Central",  70000, "2011-07-25"),
    ("U011", "Shaybah Remote Unit",        "Remote Ops",      "Southern", 18000, "2020-02-14"),
    ("U012", "Khurais Production Field",   "Production",      "Central",  55000, "2012-10-08"),
]

def generate_dim_unit() -> pd.DataFrame:
    df = pd.DataFrame(UNITS, columns=[
        "UnitID", "UnitName", "UnitType", "Region", "Capacity", "CommissionDate"
    ])
    df.insert(0, "UnitKey", range(1, len(df) + 1))
    df["IsActive"] = 1
    print(f"  DimUnit:    {len(df):,} rows")
    return df


# ─────────────────────────────────────────
# DIM SHIFT & DIM PRIORITY
# ─────────────────────────────────────────

def generate_dim_shift() -> pd.DataFrame:
    return pd.DataFrame([
        (1, "S1", "Morning",   6,  14),
        (2, "S2", "Afternoon", 14, 22),
        (3, "S3", "Night",     22, 6),
    ], columns=["ShiftKey", "ShiftCode", "ShiftName", "StartHour", "EndHour"])

def generate_dim_priority() -> pd.DataFrame:
    return pd.DataFrame([
        (1, "P1", "Critical", 2),
        (2, "P2", "High",     8),
        (3, "P3", "Medium",   24),
        (4, "P4", "Low",      72),
    ], columns=["PriorityKey", "PriorityCode", "PriorityName", "SLAHours"])


# ─────────────────────────────────────────
# FACT OPERATIONS
# ─────────────────────────────────────────

def generate_fact_operations(dim_date: pd.DataFrame, dim_unit: pd.DataFrame) -> pd.DataFrame:
    """
    Generates one record per unit per shift per day.
    Applies realistic patterns: seasonal variation, weekend dips,
    random downtime events, and gradual improvement trend.
    """
    records = []
    op_id = 1

    for _, unit in dim_unit.iterrows():
        capacity = unit["Capacity"]
        unit_key = unit["UnitKey"]

        # Unit-level performance baseline (some units perform better)
        baseline_efficiency = np.random.uniform(0.88, 0.97)

        for _, date_row in dim_date.iterrows():
            date_key    = date_row["DateKey"]
            month_num   = date_row["MonthNumber"]
            is_weekend  = date_row["IsWeekend"]
            year        = date_row["Year"]

            # Seasonal factor: summer months slightly lower (heat-related)
            seasonal = 1.0 - 0.03 * (1 if month_num in [6, 7, 8] else 0)

            # Weekend slight dip
            weekend_factor = 0.97 if is_weekend else 1.0

            # Year-over-year improvement
            yoy_improvement = 1.02 if year == 2024 else 1.0

            for shift_key in [1, 2, 3]:
                # Rare unplanned downtime event (5% probability per shift)
                downtime = 0.0
                if random.random() < 0.05:
                    downtime = round(random.uniform(0.5, 4.0), 1)

                # Planned maintenance (2% probability — usually during day shifts)
                planned_dt = 0.0
                if shift_key == 1 and random.random() < 0.02:
                    planned_dt = round(random.uniform(1.0, 6.0), 1)

                # Effective hours
                effective_hours = max(0, 8.0 - downtime - planned_dt)
                utilization = round(effective_hours / 8.0 * 100, 2)

                # Actual output
                noise = np.random.normal(0, 0.015)
                actual = round(
                    capacity * (effective_hours / 8.0) * baseline_efficiency
                    * seasonal * weekend_factor * yoy_improvement * (1 + noise),
                    0
                )
                actual = max(0, actual)

                # Target = 95% of capacity per shift
                target = round(capacity * 0.95, 0)

                # Operating cost — roughly proportional to output
                base_cost_per_unit = np.random.uniform(1.5, 2.5)
                cost = round(actual * base_cost_per_unit, 0)

                records.append({
                    "OperationID":     op_id,
                    "DateKey":         date_key,
                    "UnitKey":         unit_key,
                    "ShiftKey":        shift_key,
                    "ActualOutput":    actual,
                    "TargetOutput":    target,
                    "DowntimeHours":   downtime,
                    "PlannedDowntime": planned_dt,
                    "UtilizationRate": utilization,
                    "OperatingCost":   cost,
                })
                op_id += 1

    df = pd.DataFrame(records)
    print(f"  FactOperations: {len(df):,} rows")
    return df


# ─────────────────────────────────────────
# FACT INCIDENTS
# ─────────────────────────────────────────

INCIDENT_TYPES = ["Equipment Failure", "Process Deviation", "Safety", "Instrumentation"]
ROOT_CAUSES = [
    "Pump seal failure - scheduled replacement overdue",
    "Sensor malfunction due to sand ingress",
    "Pressure drop due to partial valve closure",
    "Control valve actuator failure",
    "Heat exchanger tube leak",
    "Rotating equipment bearing wear",
    "Compressor failure - spare parts delay",
    "Pipeline pig receiver valve malfunction",
    "Gas leak - flange gasket replacement",
    "Power outage - generator trip",
    "Level sensor drift - calibration required",
    "Filter blockage - buildup of solids",
]
TEAMS = [
    "Mechanical Team A", "Mechanical Team B",
    "Instrumentation Team", "Safety & Integrity Team",
    "Process Team A", "Process Team B", "Electrical Team"
]

def generate_fact_incidents(dim_date: pd.DataFrame, dim_unit: pd.DataFrame) -> pd.DataFrame:
    records = []
    date_keys = dim_date["DateKey"].tolist()
    full_dates = pd.to_datetime(dim_date["FullDate"]).tolist()
    date_map = dict(zip(date_keys, full_dates))

    # ~4 incidents per unit per year on average
    target_count = len(dim_unit) * 2 * 4  # 2 years

    for i in range(target_count):
        unit_row  = dim_unit.sample(1).iloc[0]
        date_key  = random.choice(date_keys)
        opened_dt = date_map[date_key] + timedelta(hours=random.randint(0, 23), minutes=random.randint(0, 59))

        # Priority weighted towards medium/high
        priority_key = random.choices([1, 2, 3, 4], weights=[0.08, 0.22, 0.45, 0.25])[0]
        sla_hours    = {1: 2, 2: 8, 3: 24, 4: 72}[priority_key]

        # Resolution time: usually within SLA, sometimes breached
        breach_prob = {1: 0.10, 2: 0.08, 3: 0.05, 4: 0.12}[priority_key]
        within_sla  = random.random() > breach_prob

        if within_sla:
            resolve_hours = random.uniform(0.5, sla_hours * 0.9)
        else:
            resolve_hours = random.uniform(sla_hours * 1.1, sla_hours * 3)

        resolved_dt = opened_dt + timedelta(hours=resolve_hours)

        records.append({
            "IncidentID":       i + 1,
            "IncidentCode":     f"INC-{opened_dt.year}-{str(i+1).zfill(4)}",
            "DateKey":          date_key,
            "UnitKey":          int(unit_row["UnitKey"]),
            "PriorityKey":      priority_key,
            "IncidentType":     random.choice(INCIDENT_TYPES),
            "OpenedAt":         opened_dt.strftime("%Y-%m-%d %H:%M"),
            "ResolvedAt":       resolved_dt.strftime("%Y-%m-%d %H:%M"),
            "ResolvedWithinSLA": int(within_sla),
            "RootCause":        random.choice(ROOT_CAUSES),
            "AssignedTeam":     random.choice(TEAMS),
            "Status":           "Resolved",
        })

    df = pd.DataFrame(records)
    print(f"  FactIncidents:  {len(df):,} rows")
    return df


# ─────────────────────────────────────────
# MAIN
# ─────────────────────────────────────────

def main():
    print("\nGenerating dimension tables...")
    dim_date     = generate_dim_date(START_DATE, END_DATE)
    dim_unit     = generate_dim_unit()
    dim_shift    = generate_dim_shift()
    dim_priority = generate_dim_priority()

    print("\nGenerating fact tables (this may take a moment)...")
    fact_ops      = generate_fact_operations(dim_date, dim_unit)
    fact_incidents = generate_fact_incidents(dim_date, dim_unit)

    print(f"\nSaving CSVs to {OUTPUT_DIR}/...")
    dim_date.to_csv(f"{OUTPUT_DIR}/dim_date.csv", index=False)
    dim_unit.to_csv(f"{OUTPUT_DIR}/dim_unit.csv", index=False)
    dim_shift.to_csv(f"{OUTPUT_DIR}/dim_shift.csv", index=False)
    dim_priority.to_csv(f"{OUTPUT_DIR}/dim_priority.csv", index=False)
    fact_ops.to_csv(f"{OUTPUT_DIR}/fact_operations.csv", index=False)
    fact_incidents.to_csv(f"{OUTPUT_DIR}/fact_incidents.csv", index=False)

    print("\nDone! Summary:")
    print(f"  Total operational records : {len(fact_ops):,}")
    print(f"  Total incident records    : {len(fact_incidents):,}")
    print(f"  Date range                : {START_DATE.date()} to {END_DATE.date()}")
    print(f"  Production units          : {len(dim_unit)}")
    print(f"\nNext step: Open Power BI Desktop and load the CSV files from {OUTPUT_DIR}/")


if __name__ == "__main__":
    main()

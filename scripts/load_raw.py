"""Load the generated CSV files into DuckDB schema `raw` (the "EL" step before dbt).

Run from the project root:
    python data_generation/generate_wallet_data.py   # creates raw_data/*.csv
    python scripts/load_raw.py                       # creates warehouse.duckdb with schema raw
"""
import os
import sys
import duckdb

TABLES = ["users", "merchants", "transactions", "app_events", "promotions", "promo_redemptions"]
CSV_DIR = "raw_data"
DB_PATH = "warehouse.duckdb"

missing = [t for t in TABLES if not os.path.exists(f"{CSV_DIR}/{t}.csv")]
if missing:
    sys.exit(f"Missing CSV files in {CSV_DIR}/: {missing}. Run data_generation/generate_wallet_data.py first.")

con = duckdb.connect(DB_PATH)
con.sql("CREATE SCHEMA IF NOT EXISTS raw")
for t in TABLES:
    con.sql(f"CREATE OR REPLACE TABLE raw.{t} AS SELECT * FROM read_csv_auto('{CSV_DIR}/{t}.csv')")
    n = con.sql(f"SELECT COUNT(*) FROM raw.{t}").fetchall()[0][0]
    print(f"raw.{t:20s} {n:>10,d} rows")
con.close()

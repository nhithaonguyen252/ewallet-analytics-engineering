"""Export every metric_* table to CSV so it can be used in a BI tool (e.g. Looker Studio via Google Sheets).

Run from the project root, after `dbt build`:
    python scripts/export_metrics.py
"""
import os
import duckdb

con = duckdb.connect("warehouse.duckdb", read_only=True)
rows = con.sql(
    "select table_schema, table_name from information_schema.tables "
    "where table_name like 'metric_%' order by 1, 2"
).fetchall()

os.makedirs("exports", exist_ok=True)
for schema, table in rows:
    path = f"exports/{table}.csv"
    con.execute(f"COPY (SELECT * FROM {schema}.{table}) TO '{path}' (HEADER, DELIMITER ',')")
    print(f"exported {schema}.{table} -> {path}")
print(f"\nDone: {len(rows)} files in exports/")

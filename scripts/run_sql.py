"""Run a .sql file with DuckDB and print every result.

Usage (from the ProjectS2C folder):
    python scripts/run_sql.py sql/proof/01-source-profiling.sql
Statements are separated by a semicolon at the end of a line.
"""
import sys
from pathlib import Path

import duckdb

sql = Path(sys.argv[1]).read_text()
con = duckdb.connect()
for stmt in sql.split(";\n"):
    lines = [l for l in stmt.strip().splitlines()]
    code = "\n".join(l for l in lines if not l.strip().startswith("--")).strip()
    if not code:
        continue
    title = next((l.strip("- ").strip() for l in lines if l.strip().startswith("--") and any(ch.isalnum() for ch in l)), code.splitlines()[0])
    print(f"\n=== {title}")
    result = con.sql(code)
    if result is not None:
        result.show(max_width=200)



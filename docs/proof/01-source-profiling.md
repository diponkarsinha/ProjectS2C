# Proof 01 · Profile every source before building

Closes the GitHub issue "Proof 01: Profile every source before building".

## What I did

Profiled every Data-S2C history file with DuckDB (CSV, Parquet, JSON) and Python (XML), before designing any table. DuckDB read the files in place; nothing was copied.

- SQL: [`sql/proof/01-source-profiling.sql`](../../sql/proof/01-source-profiling.sql)
- XML profiling: [`scripts/profile_xml.py`](../../scripts/profile_xml.py)
- Full output: [`01-output.txt`](01-output.txt)
- Source catalog (every source, table and column): [`01-source-catalog.md`](01-source-catalog.md)

## Results

| Source | Format | Rows | Key | Distinct keys | Duplicates | Date range | Notes |
| --- | --- | --- | --- | --- | --- | --- | --- |
| SAP po_items | CSV `;` | 3,244 | EBELN + EBELP | 3,244 | 0 | BEDAT 2026-01-01 → 2026-10-30 | deleted lines: 20 · without contract: 74.7 % · 0 nulls in key columns · 6 currencies |
| SAP invoices | Parquet | 2,451 | BELNR + BUZEI | 2,451 | 0 | BUDAT 2026-01-07 → 2026-11-03 | credit notes: 20 · orphans: 5 |
| SAP suppliers | XML | 208 | LIFNR | 208 | 0 | — | missing VAT: 0 · blocked: 6 · 0 PO suppliers missing in master |
| SAP fx_rates | XML | months: 22 | month + currency | — | — | 2025-01 → 2026-10 | currencies: CHF, CNY, GBP, INR, USD · one month has only 4 |
| Ariba contracts | JSON | 268 | contractId | 268 | 0 | 2023-01-18 → 2029-11-16 | 156 supplier VATs · PO contract ids missing in Ariba: 0 of 167 |
| Ariba sourcing events | JSON | 180 | eventId | 180 | 0 | — | Completed 153 · Cancelled 15 · Closed 8 · Open 4 |
| Ariba sourcing requests | JSON, 3 pages | 300 | request_id | 300 | 0 | created 2025-11-03 → 2026-10-15 | |
| Supplier risk ESG | JSON | 170 | vatNumber | 170 | 0 | — | |
| Cost centers / categories / approvals | CSV | 20 / 25 / 578 | kostl / category_id / approval_id | 20 / 25 / 578 | 0 / 0 / 0 | — | |

## Surprises and how the pipeline will handle them

| Found | Handling in Part B |
| --- | --- |
| SAP numbers use a decimal comma (`10084,12`) | convert in staging: `replace('.', '')`, then `replace(',', '.')` |
| Keys have leading zeros (`EBELP 00010`, `LIFNR 0000100175`) | keep them as text, never as numbers |
| Most PO lines have no contract (74.7 %, `KONNR` empty) | expected; drives the "spend under contract" KPI |
| 20 deleted PO lines (`LOEKZ = L`) | exclude from spend |
| PO lines in 6 currencies | convert to EUR with fx_rates |
| One month of FX rates has 4 currencies instead of 5 | fill from the closest month or flag; decide in Stage 6 |
| 20 invoice credit notes (`SHKZG = H`) | make the amount negative |
| 5 invoice lines point to a PO line that does not exist | keep them, flag as "no PO match" in KPI 11 |
| Dates as `YYYYMMDD` text in SAP, ISO in Ariba | parse each in staging into DATE |
| Contracts have a start and an end date | count spend as "under contract" only if the order date is inside the term |
| 6 blocked suppliers (`SPERR`) | keep them, flag as blocked |
| Approvals contain names and emails | personal data: mask in reporting |
| Risk events come in 3 versions (v1, v2, v3) from the live stream | not in these history files; profile in Stage 4, map all versions to one shape in Stage 6 |
| XML can't be read by DuckDB | small Python parser in the load step |

## Screenshot

![DuckDB profiling output](img/01-profiling.png)

# Proof 01 · Profile every source before building

Closes the GitHub issue "Proof 01: Profile every source before building".

## What I did

Profiled every Data-S2C history file with DuckDB (CSV, Parquet, JSON) and Python (XML), before designing any table. DuckDB read the files in place; nothing was copied.

- SQL: [`sql/proof/01-source-profiling.sql`](../../sql/proof/01-source-profiling.sql)
- XML profiling: [`scripts/profile_xml.py`](../../scripts/profile_xml.py)
- Full output: [`01-output.txt`](01-output.txt)

## Results

Fill this table from `01-output.txt` (real numbers only).

| Source | Format | Rows | Key | Distinct keys | Duplicates | Date range | Notes |
| --- | --- | --- | --- | --- | --- | --- | --- |
| SAP po_items | CSV `;` | | EBELN + EBELP | | | BEDAT … | deleted lines: · without contract: % |
| SAP invoices | Parquet | | BELNR + BUZEI | | | BUDAT … | credit notes: · orphans: |
| SAP suppliers | XML | | LIFNR | | | | missing VAT: · blocked: |
| SAP fx_rates | XML | months: | month + currency | | | | currencies: |
| Ariba contracts | JSON | | contractId | | | | PO contract ids missing in Ariba: |
| Ariba sourcing events | JSON | | eventId | | | | |
| Ariba sourcing requests | JSON, 3 pages | | request_id | | | | |
| Supplier risk ESG | JSON | | vatNumber | | | | |
| Cost centers / categories / approvals | CSV | | | | | | |

## Surprises and how the pipeline will handle them

| Found | Handling in Part B |
| --- | --- |
| SAP numbers use a decimal comma (`10084,12`) | convert in staging: `replace('.', '')`, then `replace(',', '.')` |
| Keys have leading zeros (`EBELP 00010`, `LIFNR 0000100175`) | keep them as text, never as numbers |
| Most PO lines have no contract (`KONNR` empty) | expected; drives the "spend under contract" KPI |
| One month of FX rates has 4 currencies instead of 5 | fill from the closest month or flag; decide in Stage 6 |
| Dates as `YYYYMMDD` text in SAP, ISO in Ariba | parse each in staging into DATE |
| XML can't be read by DuckDB | small Python parser in the load step |

Add anything else you notice.

## Screenshot

![DuckDB profiling output](img/01-profiling.png)

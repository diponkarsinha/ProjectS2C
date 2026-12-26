# Proof 02 · Define the KPIs and a data contract

Closes the GitHub issue "Proof 02: Define the KPIs and a data contract".

## KPIs

| KPI | Formula | Grain | Owner | Refresh |
| --- | --- | --- | --- | --- |
| Spend under contract % | spend on PO lines with a contract ÷ all spend × 100, in EUR | month × category × company code | Head of Procurement | daily by 07:00 |
| Invoice coverage % | PO lines with at least one invoice ÷ all open PO lines × 100 | month × supplier | Accounts payable lead | daily by 07:00 |
| Invoice price variance % | (invoiced amount − PO amount) ÷ PO amount × 100, on matched lines | month × supplier | Accounts payable lead | daily by 07:00 |
| Spend with high-risk suppliers | spend on suppliers with financial risk score ≥ 7 (latest assessment) | month × supplier | Supplier risk manager | daily by 07:00 |
| Sourcing cycle time | days from request created to event award, median | month × category | Sourcing lead | daily by 07:00 |

Spend is converted to EUR with the SAP monthly average rate (rate type M) of the order month. Deleted PO lines (`LOEKZ` set) are excluded everywhere.

Baseline numbers from the raw files (before any modelling): see [`sql/proof/02-kpis-and-contract.sql`](../../sql/proof/02-kpis-and-contract.sql) and fill in your real results here:

| KPI | Baseline from raw data |
| --- | --- |
| Spend under contract % (per currency, before FX) | |
| Invoice coverage % | |
| Invoice price variance % | |

## SLA

Yesterday's spend KPIs are in the dashboard by 07:00 Prague time on working days.

## Data contract

The contract for SAP `po_items` is [`contracts/po_items.yml`](../../contracts/po_items.yml): columns, types, key, allowed values and freshness. The contract checks in the SQL file show whether today's file meets it.

| Check | Result |
| --- | --- |
| key EBELN + EBELP unique | |
| required columns not null | |
| WAERS in allowed list | |
| BEDAT is a real date | |

## Sign-off

Agreed with Adam Keller (procurement, in the game) on: _date_.

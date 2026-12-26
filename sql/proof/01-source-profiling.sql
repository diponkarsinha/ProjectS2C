-- Proof 01 · Profile every source before building
-- Run from the ProjectS2C folder (Data-S2C sits next to it):
--   python scripts/run_sql.py sql/proof/01-source-profiling.sql | tee docs/proof/01-output.txt
-- XML files (suppliers, fx_rates) are profiled with scripts/profile_xml.py: DuckDB cannot read XML.

-- views: one per source file (nothing is copied, DuckDB reads the files directly)
CREATE OR REPLACE VIEW po AS
SELECT * FROM read_csv('../Data-S2C/data/initial/sap/po_items/*.csv', delim=';', header=true, all_varchar=true);

CREATE OR REPLACE VIEW inv AS
SELECT * FROM read_parquet('../Data-S2C/data/initial/sap/invoices/*.parquet');

CREATE OR REPLACE VIEW contracts AS
SELECT unnest(contracts) AS c FROM read_json_auto('../Data-S2C/data/initial/ariba_contracts/contracts/*.json');

CREATE OR REPLACE VIEW events AS
SELECT unnest(records) AS e FROM read_json_auto('../Data-S2C/data/initial/ariba_sourcing/events/*.json');

CREATE OR REPLACE VIEW requests AS
SELECT unnest(result) AS r FROM read_json_auto('../Data-S2C/data/initial/ariba_sourcing/requests/*.json');

CREATE OR REPLACE VIEW risk AS
SELECT unnest(suppliers) AS s FROM read_json_auto('../Data-S2C/data/initial/supplier_risk/risk_esg/*.json');



-- 1 SAP po_items (CSV, ; separated, decimal comma): rows, key, dates, deleted, contract coverage
SELECT count(*)                                                          AS row_count,
       count(DISTINCT concat(EBELN, '-', EBELP))                         AS distinct_po_lines,
       count(*) - count(DISTINCT concat(EBELN, '-', EBELP))              AS duplicate_rows,
       min(BEDAT)                                                        AS first_order,
       max(BEDAT)                                                        AS last_order,
       count(*) FILTER (WHERE coalesce(LOEKZ, '') <> '')                 AS deleted_lines,
       round(100.0 * count(*) FILTER (WHERE coalesce(KONNR, '') = '') / count(*), 1) AS pct_without_contract
FROM po;

-- 1b po_items: nulls in the key and required columns
SELECT count(*) FILTER (WHERE EBELN IS NULL) AS null_ebeln,
       count(*) FILTER (WHERE EBELP IS NULL) AS null_ebelp,
       count(*) FILTER (WHERE LIFNR IS NULL) AS null_lifnr,
       count(*) FILTER (WHERE NETWR IS NULL) AS null_netwr,
       count(*) FILTER (WHERE WAERS IS NULL) AS null_waers
FROM po;

-- 1c po_items: SAP numbers use a decimal comma, so they must be converted
SELECT NETWR AS raw_text,
       CAST(replace(replace(NETWR, '.', ''), ',', '.') AS DOUBLE) AS as_number
FROM po LIMIT 3;

-- 1d po_items: lines per currency
SELECT WAERS AS currency, count(*) AS lines FROM po GROUP BY WAERS ORDER BY lines DESC;





-- 2 SAP invoices (Parquet): rows, key, credit notes, dates
SELECT count(*)                                              AS row_count,
       count(DISTINCT concat(BELNR, '-', BUZEI))             AS distinct_invoice_lines,
       count(*) FILTER (WHERE SHKZG = 'H')                   AS credit_notes,
       min(BUDAT)                                            AS first_posting,
       max(BUDAT)                                            AS last_posting
FROM inv;

-- 2b invoices that point to a PO line that does not exist (orphans)
SELECT count(*) AS orphan_invoice_lines
FROM inv i
WHERE NOT EXISTS (SELECT 1 FROM po p WHERE p.EBELN = i.EBELN AND p.EBELP = i.EBELP);


-- 3 Ariba contracts (JSON, nested): rows, key, suppliers, term dates
SELECT count(*)                              AS row_count,
       count(DISTINCT c.contractId)          AS distinct_contracts,
       count(DISTINCT c.supplier.vatNumber)  AS distinct_supplier_vats,
       min(c.term.startDate)                 AS first_start,
       max(c.term.endDate)                   AS last_end
FROM contracts;

-- 3b contract ids used on PO lines that are missing in Ariba
SELECT count(DISTINCT KONNR) AS po_contract_ids,
       count(DISTINCT KONNR) FILTER (WHERE KONNR NOT IN (SELECT c.contractId FROM contracts)) AS missing_in_ariba
FROM po WHERE coalesce(KONNR, '') <> '';


-- 4 Ariba sourcing events (JSON)
SELECT count(*) AS row_count, count(DISTINCT e.eventId) AS distinct_events FROM events;

-- 4b events per status
SELECT e.status AS status, count(*) AS events FROM events GROUP BY e.status ORDER BY events DESC;

-- 5 Ariba sourcing requests (JSON, 3 API pages)
SELECT count(*) AS row_count, count(DISTINCT r.request_id) AS distinct_requests,
       min(r.created_at) AS first_created, max(r.created_at) AS last_created
FROM requests;

-- 6 Supplier risk ESG (JSON)
SELECT count(*) AS row_count, count(DISTINCT s.supplier.vatNumber) AS distinct_vats FROM risk;




-- 7 small reference CSVs: rows and distinct keys
SELECT 'cost_centers' AS source, count(*) AS row_count, count(DISTINCT kostl) AS distinct_keys
FROM read_csv('../Data-S2C/data/initial/sap/cost_centers/*.csv', header=true, all_varchar=true)
UNION ALL
SELECT 'categories', count(*), count(DISTINCT category_id)
FROM read_csv('../Data-S2C/data/initial/reference/categories/*.csv', header=true, all_varchar=true)
UNION ALL
SELECT 'contract_approvals', count(*), count(DISTINCT approval_id)
FROM read_csv('../Data-S2C/data/initial/ariba_contracts/approvals/*.csv', header=true, all_varchar=true);



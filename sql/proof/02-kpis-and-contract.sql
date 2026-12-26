-- Proof 02 · KPI baselines and data contract checks on the raw files
-- Run from the ProjectS2C folder:
--   python scripts/run_sql.py sql/proof/02-kpis-and-contract.sql | tee docs/proof/02-output.txt

-- views on the raw files
CREATE OR REPLACE VIEW po AS
SELECT *, CAST(replace(replace(NETWR, '.', ''), ',', '.') AS DOUBLE) AS netwr_num
FROM read_csv('../Data-S2C/data/initial/sap/po_items/*.csv', delim=';', header=true, all_varchar=true)
WHERE coalesce(LOEKZ, '') = '';

CREATE OR REPLACE VIEW inv AS
SELECT * FROM read_parquet('../Data-S2C/data/initial/sap/invoices/*.parquet');


-- ============================================================

-- KPI 1 baseline: spend under contract % per currency (EUR conversion comes in Part B- Stage 6)
SELECT WAERS AS currency,
       round(sum(netwr_num), 2) AS spend,
       round(100.0 * sum(netwr_num) FILTER (WHERE coalesce(KONNR, '') <> '') / sum(netwr_num), 1) AS pct_under_contract
FROM po GROUP BY WAERS ORDER BY spend DESC;


-- ============================================================

-- KPI 2 baseline: invoice coverage % (PO lines with at least one invoice line)
SELECT count(*) AS po_lines,
       count(*) FILTER (WHERE EXISTS (SELECT 1 FROM inv i WHERE i.EBELN = po.EBELN AND i.EBELP = po.EBELP)) AS invoiced_lines,
       round(100.0 * count(*) FILTER (WHERE EXISTS (SELECT 1 FROM inv i WHERE i.EBELN = po.EBELN AND i.EBELP = po.EBELP)) / count(*), 1) AS pct_invoiced
FROM po;

-- ============================================================

-- KPI 3 baseline: invoice price variance % on matched lines (debit lines only - The exact number comes in Stage 6)
WITH matched AS (
  SELECT p.EBELN, p.EBELP, p.netwr_num AS po_amount, sum(i.WRBTR) AS invoiced
  FROM po p JOIN inv i ON i.EBELN = p.EBELN AND i.EBELP = p.EBELP AND i.SHKZG = 'S'
  GROUP BY p.EBELN, p.EBELP, p.netwr_num)
SELECT count(*) AS matched_lines,
       round(100.0 * (sum(invoiced) - sum(po_amount)) / sum(po_amount), 2) AS price_variance_pct,
       count(*) FILTER (WHERE abs(invoiced - po_amount) > 0.01) AS lines_with_variance
FROM matched;


-- ============================================================


-- contract check 1: key EBELN + EBELP is unique
SELECT count(*) - count(DISTINCT concat(EBELN, '-', EBELP)) AS duplicate_keys FROM po;

-- contract check 2: required columns are not empty
SELECT count(*) FILTER (WHERE coalesce(EBELN, '') = '' OR coalesce(EBELP, '') = '' OR coalesce(LIFNR, '') = ''
                           OR coalesce(BEDAT, '') = '' OR coalesce(NETWR, '') = '' OR coalesce(WAERS, '') = '') AS rows_missing_required
FROM po;

-- contract check 3: currency is in the allowed list
SELECT count(*) FILTER (WHERE WAERS NOT IN ('EUR', 'USD', 'CHF', 'GBP', 'INR', 'CNY')) AS bad_currency FROM po;

-- contract check 4: BEDAT and AEDAT are real dates in YYYYMMDD
SELECT count(*) FILTER (WHERE try_strptime(BEDAT, '%Y%m%d') IS NULL) AS bad_bedat,
       count(*) FILTER (WHERE try_strptime(AEDAT, '%Y%m%d') IS NULL) AS bad_aedat
FROM po;

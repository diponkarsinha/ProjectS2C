# Proof 21 · Data Factory pulls the API and the database into the landing zone

## What
Files are pushed by their source; the Ariba API and the WMS database must be pulled. Azure Data Factory does it, built with Terraform, with no password anywhere.

## How
- [`infra/azure/adf.tf`](../../infra/azure/adf.tf): `adf-ps2c-dev` with a managed identity, roles: write `landing` only, read Key Vault secrets
- `pl_pull_ariba_api`: pages through `GET /api/requests?page=n` until a page is empty → `landing/ariba_sourcing/requests/yyyy/mm/dd/`
- `pl_copy_sql`: copies `dbo.goods_receipts` → `landing/wms/goods_receipts/yyyy/mm/dd/` as Parquet (full copy; Proof 11 makes it incremental)
- The API's function key lives in Key Vault `kv-ps2c-dev`; ADF reads it at run time. A real SAP or Ariba password would live there too
- The database user for ADF has read only (`db_datareader`)

## Proof
- The 2 pipelines: ![api pipeline](img/21-api-pipeline.png) ![sql pipeline](img/21-sql-pipeline.png)
- Both runs succeeded: ![monitor](img/21-monitor.png)
- The files in landing/: ![landing](img/21-landing.png)
- Built by PR #___

# ProjectS2C

Procurement analytics platform for a pharma group (source-to-contract): SAP and Ariba data into Azure and Snowflake, modelled with dbt and run by Airflow, so procurement sees spend under contract, maverick spend, price variance and invoice matching every morning.

The source systems are simulated in a separate repo, [Data-S2C](https://github.com/diponkarsinha/Data-S2C): 5 source systems plus reference files, 14 tables.

## Stages

| Stage | What | Status |
| --- | --- | --- |
| 1 · Requirements | KPIs, sources, rules, profiling, data contracts | done |
| 2 · Foundation | Terraform state, protected main + CI, cost guards | done |
| 3 · Infrastructure | dev, test and prod; CI login with OIDC | done |
| 4 · Connect | all sources land in one landing zone; quarantine | |
| 5 · Load | COPY INTO every format; incremental loads | |
| 6 · Transform | dbt: star schema, SCD 1 and 2, risk events, schema drift | |
| 7 · Orchestrate | Airflow: safe re-runs and backfill | |
| 8 · Test & monitor | dbt tests, query speed, freshness and cost | |

## Proofs

Each proof is a GitHub issue, closed by a pull request with its evidence.

| Proof | Evidence |
| --- | --- |
| 01 · Profile every source before building | [docs/proof/01-source-profiling.md](docs/proof/01-source-profiling.md) · [source catalog](docs/proof/01-source-catalog.md) |
| 02 · Define the KPIs and a data contract | [docs/proof/02-kpis-and-contract.md](docs/proof/02-kpis-and-contract.md) · [contracts/](contracts/) |
| 05 · Cost guards before any resource | [docs/proof/05-cost-guards.md](docs/proof/05-cost-guards.md) · [snowflake/cost_guards.sql](snowflake/cost_guards.sql) |
| 03 · Remote Terraform state with locking | [docs/proof/03-terraform-state.md](docs/proof/03-terraform-state.md) · [infra/](infra/) |
| 04 · Protected main branch and CI on every pull request | [docs/proof/04-branch-protection-ci.md](docs/proof/04-branch-protection-ci.md) · [.github/workflows/](.github/workflows/) |
| 07 · CI logs in to Azure with OIDC, no secrets | [docs/proof/07-oidc-login.md](docs/proof/07-oidc-login.md) · [infra/bootstrap/create_github_oidc.sh](infra/bootstrap/create_github_oidc.sh) |
| 06 · dev, test and prod from one codebase | [docs/proof/06-environments.md](docs/proof/06-environments.md) · [infra/azure/envs/](infra/azure/envs/) |

## Folders

| Folder | What is in it |
| --- | --- |
| `contracts/` | one data contract per source table (14) |
| `sql/proof/` | the SQL behind each proof |
| `scripts/` | `run_sql.py` runs a .sql file with DuckDB; `profile_xml.py` profiles the SAP XML files |
| `docs/proof/` | write-ups, outputs and screenshots |
| `infra/` | Terraform: state in a locked Azure container, dev, test and prod (Proofs 03, 06, 07) |
| `snowflake/` | `cost_guards.sql`: own warehouse and resource monitor (Proof 05) |
| `.github/` | GitHub Actions: CI checks, Azure login, deploy |

## Run the Stage 1 checks locally

Data-S2C must sit next to this folder.

```
python3 -m venv .venv
source .venv/bin/activate
pip install duckdb
python scripts/run_sql.py sql/proof/01-source-profiling.sql
python scripts/profile_xml.py
python scripts/run_sql.py sql/proof/02-kpis-and-contract.sql
```

| 22 · The source side in Azure, built with Terraform | [docs/proof/22-source-infra.md](docs/proof/22-source-infra.md) · [infra/azure/sources.tf](infra/azure/sources.tf) |

| 21 · Data Factory pulls the API and the database | [docs/proof/21-adf-pull.md](docs/proof/21-adf-pull.md) · [infra/azure/adf.tf](infra/azure/adf.tf) |

| 08 · All 5 sources land in one landing zone | [docs/proof/08-landing-zone.md](docs/proof/08-landing-zone.md) |
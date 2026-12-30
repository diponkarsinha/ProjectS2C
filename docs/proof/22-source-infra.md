# Proof 22 · The source side in Azure, built with Terraform

## What
The 5 Data-S2C sources now have real places to send data: a lake, a database, an API host and a stream. Built by Terraform in dev only, no passwords anywhere.

## How
- [`infra/azure/sources.tf`](../../infra/azure/sources.tf): lake `landing` + `quarantine` (keys off), Azure SQL on the free offer (Entra ID only), the Ariba API on Azure Functions (Flex Consumption), Event Hubs + Capture behind the switch `run_eventhub` (off)
- `enable_sources = true` only in [`envs/dev.tfvars`](../../infra/azure/envs/dev.tfvars): the deploy builds them once, test and prod show No changes
- [`infra/bootstrap/create_ingest_identity.sh`](../../infra/bootstrap/create_ingest_identity.sh): `gh-ps2c-ingest`, OIDC on Data-S2C's main branch, roles: write landing, SQL firewall, deploy the API (and send events when Event Hubs is on)
- The Terraform robot got one more role, Role Based Access Control Administrator, only on rg-ps2c-dev: it gives the Function its storage role

## Cost per month
| Resource | Cost |
| --- | --- |
| Lake and API storage | cents |
| Azure SQL (free offer, auto-pause) | 0 |
| Function App (Flex Consumption, free grant) | about 0 |
| Event Hubs Standard | about 20–25 USD if left on: off, on only for a test |

## Proof
- The resources in rg-ps2c-dev: ![resources](img/22-resources.png)
- The deploy: dev added them, test and prod No changes (PR #___): ![deploy](img/22-deploy.png)
- Data-S2C's first real delivery: ![ingest](img/22-ingest-run.png)

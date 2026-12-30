# Proof 03 · Remote Terraform state with locking

## What
Terraform's state (its memory of what exists in Azure) lives in a locked Azure Storage container, not on my laptop and never in Git.

## How
- Bootstrap script: [`infra/bootstrap/create_tfstate.sh`](../../infra/bootstrap/create_tfstate.sh) creates resource group `rg-s2c-tfstate`, a storage account and the container `tfstate` (once)
- Backend: [`infra/azure/backend.tf`](../../infra/azure/backend.tf) with `backend "azurerm" {}`, names in `infra/azure/envs/backend.hcl` (kept on my Mac, ignored by Git; the bootstrap script recreates it), one key per environment (`ps2c-azure-dev.tfstate`)
- First resource: [`infra/azure/main.tf`](../../infra/azure/main.tf) creates `rg-ps2c-dev` with tags project, owner, env

## How the state is protected
| Protection | How |
| --- | --- |
| No keys anywhere | shared-key access is off; Terraform logs in with Entra ID (`use_azuread_auth = true`) |
| Never in Git | `.gitignore`: `*.tfstate`, `*.tfstate.*`, `.terraform/`, `tfplan*` |
| Locking | the azurerm backend takes a blob lease: a second run waits or fails with "Error acquiring the state lock" |
| Recovery | blob versioning + 14 days soft delete |
| Can't be deleted by accident | resource lock `CanNotDelete` on `rg-s2c-tfstate` |

## Evidence
- `terraform init` using the remote backend: ![init](img/03-init.png)
- The lock: a second plan while the first holds the state: ![lock](img/03-lock.png)
- The state file in the container: ![state](img/03-state-blob.png)

# Proof 06 · dev, test and prod from one codebase

## What
The same Terraform code builds every environment. Only a one-line .tfvars file differs.

## How
- One codebase: [`infra/azure/main.tf`](../../infra/azure/main.tf)
- One file per environment: [`dev.tfvars`](../../infra/azure/envs/dev.tfvars), [`test.tfvars`](../../infra/azure/envs/test.tfvars), [`prod.tfvars`](../../infra/azure/envs/prod.tfvars)
- One state file per environment: `ps2c-azure-dev.tfstate`, `ps2c-azure-test.tfstate`, `ps2c-azure-prod.tfstate`, so a broken dev can't touch prod
- [`.github/workflows/deploy.yml`](../../.github/workflows/deploy.yml): every merge to main that changes `infra/azure` runs dev → test → prod-plan → prod. prod-plan shows the prod plan; prod waits for my approval
- [`.github/workflows/terraform-env.yml`](../../.github/workflows/terraform-env.yml): the steps for one environment: OIDC login, init with its own state, plan, apply

## Proof
- Three resource groups, tagged project, owner and env: ![resource groups](img/06-resource-groups.png)
- prod waits for approval after its plan: ![prod approval](img/06-prod-approval.png)
- Deployed by PR #___

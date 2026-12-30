# Proof 07 · CI logs in to Azure with OIDC, no secrets

## What
GitHub Actions signs in to Azure with a short-lived token. No password or client secret exists, so none can leak or expire.

## How
- [`infra/bootstrap/create_github_oidc.sh`](../../infra/bootstrap/create_github_oidc.sh): app registration `gh-ps2c-terraform`, one federated credential per GitHub environment (dev, test, prod-plan, prod), roles Contributor (subscription) and Storage Blob Data Contributor (state storage). Safe to re-run.
- [`.github/workflows/azure-login.yml`](../../.github/workflows/azure-login.yml): `permissions: id-token: write`, `environment: dev`, `azure/login` with client, tenant and subscription ID
- The 3 IDs are GitHub secrets: this repo is public, so its Actions logs are public, and secrets are masked in them

## Proof
- One federated credential per environment: ![federated credentials](img/07-federated-credentials.png)
- No client secret exists: ![no client secret](img/07-no-client-secret.png)
- A green run that logged in (PR #19): ![login run](img/07-login-run.png)
- The pull request with all 3 checks green and the deployment to dev: ![pr checks](img/07-pr-checks.png)
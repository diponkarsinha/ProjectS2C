terraform {
  required_version = ">= 1.6.0, < 2.0.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
  }

  # Partial config: the names come from envs/backend.hcl (on your Mac) or GitHub secrets (in CI),
  # the key is one state file per environment, never shared with another project:
  # terraform -chdir=infra/azure init -backend-config=envs/backend.hcl -backend-config="key=ps2c-azure-dev.tfstate"
  # terraform -chdir=infra/azure plan -var-file=envs/dev.tfvars
  # No keys here: Terraform logs in with Entra ID (use_azuread_auth = true), in CI with OIDC.

  backend "azurerm" {}
}

provider "azurerm" {
  features {}
  storage_use_azuread = true
}

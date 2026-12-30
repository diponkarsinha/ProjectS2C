terraform {
  required_version = ">= 1.6.0, < 2.0.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
    # Only for a setting azurerm doesn't have yet: the Azure SQL free offer (Proof 22).
    azapi = {
      source  = "Azure/azapi"
      version = "~> 2.14"
    }
    # time_sleep: wait until a new role works before using it (Event Hubs Capture, Proof 08).
    time = {
      source  = "hashicorp/time"
      version = "~> 0.14"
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
  features {
    storage {
      # Manage storage accounts through Azure Resource Manager only: with account keys off,
      # reading their data-plane settings would need extra data roles.
      data_plane_available = false
    }
  }
  storage_use_azuread = true
}

provider "azapi" {}

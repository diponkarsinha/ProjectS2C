terraform {
  required_version = ">= 1.6.0, < 2.0.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
  }

  # Partial config: the names come from envs/backend.hcl, the key per environment:
  # terraform -chdir=infra/azure init -backend-config=envs/backend.hcl -backend-config="key=azure-dev.tfstate"
  # No keys here: Terraform logs in with your Entra ID (use_azuread_auth = true).
  backend "azurerm" {}
}

provider "azurerm" {
  features {}
  storage_use_azuread = true
}

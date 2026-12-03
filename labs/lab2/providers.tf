terraform {
  required_version = ">= 1.9"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 5.15"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.9"
    }
  }

  # Remote state from the Lecture 2 how-to (parts 4-6). Entra ID auth instead of
  # access keys, so the caller needs Storage Blob Data Contributor on the account.
  backend "azurerm" {
    resource_group_name  = "rg-tf-state"
    storage_account_name = "sttfstateg7clco"
    container_name       = "tfstatelabs"
    key                  = "lab2.tfstate"
    use_azuread_auth     = true
  }
}

# The subscription comes from ARM_SUBSCRIPTION_ID: exported locally,
# set from the repository variable AZURE_SUBSCRIPTION_ID in the pipeline.
provider "azurerm" {
  features {}

  # Microsoft.Storage is already registered; skip the slow automatic registration.
  resource_provider_registrations = "none"
}

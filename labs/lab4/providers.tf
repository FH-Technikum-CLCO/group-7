terraform {
  required_version = ">= 1.9"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 5.15"
    }
  }

  # Same state storage as the other labs, separate file (key) for Lab 4
  backend "azurerm" {
    resource_group_name  = "rg-tf-state"
    storage_account_name = "sttfstateg7clco"
    container_name       = "tfstatelabs"
    key                  = "lab4.tfstate"
    use_azuread_auth     = true
  }
}

provider "azurerm" {
  features {}

  # Policy assignments need no extra resource providers
  resource_provider_registrations = "none"
}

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

  # Same state storage as Lab 2, separate file (key) for Lab 3
  backend "azurerm" {
    resource_group_name  = "rg-tf-state"
    storage_account_name = "sttfstateg7clco"
    container_name       = "tfstatelabs"
    key                  = "lab3.tfstate"
    use_azuread_auth     = true
  }
}

provider "azurerm" {
  features {}
  # Let Terraform register what Lab 3 needs (Web, CognitiveServices, DocumentDB ...).
  resource_provider_registrations = "core"
}
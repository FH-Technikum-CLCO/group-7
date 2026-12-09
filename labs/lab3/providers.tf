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

  # Talk to storage with Entra ID instead of access keys
  # (needed because the function storage has keys disabled)

  storage_use_azuread = true

  resource_provider_registrations = "none"
  resource_providers_to_register = [
    "Microsoft.Storage",             # storage accounts (website, photos, function package)
    "Microsoft.Web",                 # function app and its plan
    "Microsoft.Insights",            # application insights
    "Microsoft.OperationalInsights", # log analytics workspace
    "Microsoft.CognitiveServices",   # document intelligence
    "Microsoft.DocumentDB",          # cosmos db
    "Microsoft.EventGrid",           # blob upload event -> function
  ]
}
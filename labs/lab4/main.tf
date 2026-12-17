# Lab 4: Azure Policy on the subscription we deploy to.
# The pipeline identity needs "Resource Policy Contributor" for this.

data "azurerm_subscription" "current" {}

locals {
  # Our EU regions (same list the student subscription allows)
  allowed_locations = ["austriaeast", "germanywestcentral", "switzerlandnorth", "norwayeast", "polandcentral"]

  # Built-in policy definitions, looked up by their fixed IDs (names).
  # effect = null: the policy has no effect parameter we set.
  policies = {
    allowed-locations = {
      definition   = "e56962a6-4747-49cd-b67b-bf8b01975c4c" # Allowed locations
      display_name = "G7: Allowed locations (EU only)"
      parameters   = { listOfAllowedLocations = { value = local.allowed_locations } }
    }
    secure-transfer = {
      definition   = "404c3081-a854-4457-ae30-26a93ef643f9" # Secure transfer to storage accounts should be enabled
      display_name = "G7: Secure transfer to storage accounts"
      parameters   = { effect = { value = "Deny" } }
    }
    no-public-blob = {
      definition   = "4fa4b6c0-31ca-4c0d-b10d-24b96f62a751" # Storage account public access should be disallowed
      display_name = "G7: No public blob access"
      parameters   = { effect = { value = "Deny" } }
    }
    rg-tag = {
      definition   = "96670d01-0a4d-4649-9c89-2d3abc0a5025" # Require a tag on resource groups
      display_name = "G7: Resource groups need a course tag"
      parameters   = { tagName = { value = "course" } }
    }
    storage-no-shared-key = {
      definition   = "8c6a50c6-9ffd-4ae7-986f-5fa6111f9a54" # Storage accounts should prevent shared key access
      display_name = "G7: Storage prevents shared key access (audit)"
      parameters   = { effect = { value = "Audit" } }
    }
    cosmos-no-local-auth = {
      definition   = "5450f5bd-9c72-4390-a9c4-a7aba4edfdd2" # Cosmos DB accounts should have local authentication disabled
      display_name = "G7: Cosmos DB local auth disabled (audit)"
      parameters   = { effect = { value = "Audit" } }
    }
    ai-no-local-auth = {
      definition   = "71ef260a-8f18-47b7-abcb-62d0673d94dc" # Azure AI Services resources should have key access disabled
      display_name = "G7: AI services key access disabled (audit)"
      parameters   = { effect = { value = "Audit" } }
    }
  }
}

data "azurerm_policy_definition" "builtin" {
  for_each = local.policies
  name     = each.value.definition
}

resource "azurerm_subscription_policy_assignment" "builtin" {
  for_each = local.policies

  name                 = "g7-${each.key}"
  display_name         = each.value.display_name
  subscription_id      = data.azurerm_subscription.current.id
  policy_definition_id = data.azurerm_policy_definition.builtin[each.key].id
  parameters           = jsonencode(each.value.parameters)
}

# Microsoft cloud security benchmark (initiative, audit only):
# gives the secure score in Defender for Cloud
data "azurerm_policy_set_definition" "mcsb" {
  name = "1f3afdf9-d0c9-4c3d-847f-89da613e70a8"
}

resource "azurerm_subscription_policy_assignment" "mcsb" {
  name                 = "g7-mcsb"
  display_name         = "G7: Microsoft cloud security benchmark (audit)"
  subscription_id      = data.azurerm_subscription.current.id
  policy_definition_id = data.azurerm_policy_set_definition.mcsb.id
  location             = "germanywestcentral"

  # Required because the initiative contains DeployIfNotExists policies.
  # We don't run remediation, so the identity gets no roles.
  identity {
    type = "SystemAssigned"
  }
}

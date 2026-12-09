# --- Database: Cosmos DB for the scanned receipts ----------------------------

# Serverless: pay per request, no fixed throughput, ideal for a demo
# with very little traffic. Keys are disabled: only identities with a
# Cosmos data role can read or write.
resource "azurerm_cosmosdb_account" "main" {
  name                = "cosmos-${var.prefix}-${random_string.suffix.result}"
  resource_group_name = azurerm_resource_group.lab3.name
  location            = var.cosmos_location
  offer_type          = "Standard"
  kind                = "GlobalDocumentDB"

  local_authentication_enabled = false

  capabilities {
    name = "EnableServerless"
  }

  consistency_policy {
    consistency_level = "Session"
  }

  geo_location {
    location          = var.cosmos_location
    failover_priority = 0
  }

  tags = var.tags
}

resource "azurerm_cosmosdb_sql_database" "receipts" {
  name                = "receipts"
  resource_group_name = azurerm_resource_group.lab3.name
  account_name        = azurerm_cosmosdb_account.main.name
}

resource "azurerm_cosmosdb_sql_container" "items" {
  name                = "items"
  resource_group_name = azurerm_resource_group.lab3.name
  account_name        = azurerm_cosmosdb_account.main.name
  database_name       = azurerm_cosmosdb_sql_database.receipts.name
  partition_key_paths = ["/id"]
}

# Cosmos DB has its own data-plane RBAC (separate from Azure RBAC).
# 00000000-0000-0000-0000-000000000002 = built-in "Cosmos DB Built-in Data Contributor".
# The pipeline can create this with plain Contributor rights.
resource "azurerm_cosmosdb_sql_role_assignment" "func" {
  resource_group_name = azurerm_resource_group.lab3.name
  account_name        = azurerm_cosmosdb_account.main.name
  role_definition_id  = "${azurerm_cosmosdb_account.main.id}/sqlRoleDefinitions/00000000-0000-0000-0000-000000000002"
  principal_id        = azurerm_function_app_flex_consumption.func.identity[0].principal_id
  scope               = azurerm_cosmosdb_account.main.id
}
